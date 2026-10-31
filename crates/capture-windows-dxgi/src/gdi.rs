//! GDI screen capture for Windows 7, which has no DXGI Desktop Duplication
//! (`docs/36_BATCH3_WIN7_WOL_PLAN.md`). `BitBlt` copies the monitor into a
//! top-down 32-bit DIB section; unchanged screens produce no frame.
use std::{
    mem::size_of,
    ptr,
    time::{Duration, Instant},
};

use media_core::VideoFrame;
use windows::Win32::{
    Foundation::{LPARAM, RECT},
    Graphics::Gdi::{
        BitBlt, CreateCompatibleDC, CreateDIBSection, DeleteDC, DeleteObject, EnumDisplayMonitors,
        GetDC, ReleaseDC, SelectObject, BITMAPINFO, BITMAPINFOHEADER, BI_RGB, CAPTUREBLT,
        DIB_RGB_COLORS, HBITMAP, HDC, HGDIOBJ, HMONITOR, SRCCOPY,
    },
    UI::WindowsAndMessaging::{
        DrawIconEx, GetCursorInfo, GetIconInfo, CURSORINFO, CURSOR_SHOWING, DI_NORMAL, ICONINFO,
    },
};

/// GDI copies the whole screen every time; keep it to about 15 frames/s.
const MIN_INTERVAL: Duration = Duration::from_millis(66);

/// Whether this Windows predates Desktop Duplication (Windows 8 = 6.2).
pub(crate) fn needs_gdi() -> bool {
    use windows::Win32::System::SystemInformation::{GetVersionExW, OSVERSIONINFOW};
    let mut info = OSVERSIONINFOW {
        dwOSVersionInfoSize: u32::try_from(size_of::<OSVERSIONINFOW>()).unwrap_or_default(),
        ..Default::default()
    };
    // SAFETY: the size field is set and the struct is writable. Without a
    // compatibility manifest Windows 8.1+ reports 6.2, which still means DXGI.
    unsafe { GetVersionExW(ptr::addr_of_mut!(info)) }.is_ok()
        && (info.dwMajorVersion, info.dwMinorVersion) < (6, 2)
}

/// Monitor rectangles in the same order as DXGI outputs: primary first, then
/// left to right.
fn monitors() -> Vec<RECT> {
    unsafe extern "system" fn collect(
        _monitor: HMONITOR,
        _dc: HDC,
        rect: *mut RECT,
        list: LPARAM,
    ) -> windows::core::BOOL {
        // SAFETY: `list` is the Vec passed below, alive for the whole call.
        let list = unsafe { &mut *(list.0 as *mut Vec<RECT>) };
        // SAFETY: Windows passes a valid monitor rectangle.
        list.push(unsafe { *rect });
        true.into()
    }
    let mut list = Vec::<RECT>::new();
    // SAFETY: the callback only appends to `list` during this call.
    let _ = unsafe {
        EnumDisplayMonitors(
            None,
            None,
            Some(collect),
            LPARAM(ptr::addr_of_mut!(list) as isize),
        )
    };
    list.sort_by(|a, b| {
        let primary = |r: &RECT| r.left == 0 && r.top == 0;
        primary(b).cmp(&primary(a)).then(a.left.cmp(&b.left))
    });
    list
}

pub(crate) struct GdiSession {
    screen: HDC,
    memory: HDC,
    bitmap: HBITMAP,
    previous_object: HGDIOBJ,
    bits: *mut u8,
    previous: Vec<u8>,
    pub(crate) left: i32,
    pub(crate) top: i32,
    pub(crate) width: u32,
    pub(crate) height: u32,
    last: Option<Instant>,
}

impl GdiSession {
    pub(crate) fn new(display_index: u32) -> Result<Self, String> {
        let rect = monitors()
            .into_iter()
            .nth(usize::try_from(display_index).unwrap_or(usize::MAX))
            .ok_or_else(|| format!("display index {display_index} is not attached"))?;
        let width = u32::try_from(rect.right - rect.left).map_err(|_| "bad monitor width")?;
        let height = u32::try_from(rect.bottom - rect.top).map_err(|_| "bad monitor height")?;
        if width == 0 || height == 0 {
            return Err("zero-sized monitor".to_owned());
        }
        // SAFETY: every handle created here is owned by the session and freed in Drop.
        unsafe {
            let screen = GetDC(None);
            let memory = CreateCompatibleDC(Some(screen));
            let info = BITMAPINFO {
                bmiHeader: BITMAPINFOHEADER {
                    biSize: u32::try_from(size_of::<BITMAPINFOHEADER>()).unwrap_or_default(),
                    biWidth: rect.right - rect.left,
                    // Negative height: top-down rows, matching BGRA frames.
                    biHeight: -(rect.bottom - rect.top),
                    biPlanes: 1,
                    biBitCount: 32,
                    biCompression: BI_RGB.0,
                    ..Default::default()
                },
                ..Default::default()
            };
            let mut bits = ptr::null_mut();
            let bitmap = CreateDIBSection(
                Some(screen),
                ptr::addr_of!(info),
                DIB_RGB_COLORS,
                ptr::addr_of_mut!(bits),
                None,
                0,
            )
            .map_err(|error| format!("create capture bitmap: {error}"))?;
            let previous_object = SelectObject(memory, bitmap.into());
            Ok(Self {
                screen,
                memory,
                bitmap,
                previous_object,
                bits: bits.cast(),
                previous: Vec::new(),
                left: rect.left,
                top: rect.top,
                width,
                height,
                last: None,
            })
        }
    }

    /// The next changed screen, or `None` when nothing changed by `deadline`.
    pub(crate) fn capture(
        &mut self,
        deadline: Instant,
        include_cursor: bool,
    ) -> Result<Option<VideoFrame>, String> {
        if let Some(last) = self.last {
            let due = last + MIN_INTERVAL;
            let now = Instant::now();
            if due > now {
                if due > deadline {
                    std::thread::sleep(deadline.saturating_duration_since(now));
                    return Ok(None);
                }
                std::thread::sleep(due - now);
            }
        }
        let started = Instant::now();
        self.last = Some(started);
        let (w, h) = (
            i32::try_from(self.width).unwrap_or(i32::MAX),
            i32::try_from(self.height).unwrap_or(i32::MAX),
        );
        // SAFETY: both DCs and the selected DIB belong to this session.
        unsafe {
            BitBlt(
                self.memory,
                0,
                0,
                w,
                h,
                Some(self.screen),
                self.left,
                self.top,
                SRCCOPY | CAPTUREBLT,
            )
            .map_err(|error| format!("copy screen: {error}"))?;
        }
        let pointer_visible = include_cursor && self.draw_cursor();
        let length = self.width as usize * self.height as usize * 4;
        // SAFETY: the DIB section holds exactly width*height 32-bit pixels and
        // GDI has finished writing (BitBlt/DrawIconEx are synchronous).
        let pixels = unsafe { std::slice::from_raw_parts(self.bits, length) };
        if pixels == self.previous.as_slice() {
            return Ok(None);
        }
        let row = self.width as usize * 4;
        let changed_rows = if self.previous.len() == length {
            pixels
                .chunks_exact(row)
                .zip(self.previous.chunks_exact(row))
                .filter(|(a, b)| a != b)
                .count()
        } else {
            self.height as usize
        };
        let mut bytes = pixels.to_vec();
        // GDI leaves the alpha byte undefined.
        for pixel in bytes.chunks_exact_mut(4) {
            pixel[3] = 255;
        }
        self.previous.clear();
        self.previous.extend_from_slice(pixels);
        #[allow(clippy::cast_precision_loss)]
        let dirty_region_ratio = changed_rows as f32 / self.height as f32;
        Ok(Some(VideoFrame {
            bytes,
            captured_at: started,
            width: self.width,
            height: self.height,
            row_pitch: self.width * 4,
            dirty_region_ratio,
            accumulated_frames: 1,
            pointer_visible,
            pointer_composited: pointer_visible,
            protected_content_masked_out: false,
            capture_latency: started.elapsed(),
        }))
    }

    /// Draws the current mouse cursor into the captured bitmap.
    fn draw_cursor(&self) -> bool {
        let mut info = CURSORINFO {
            cbSize: u32::try_from(size_of::<CURSORINFO>()).unwrap_or_default(),
            ..Default::default()
        };
        // SAFETY: cbSize is set; the icon info bitmaps are deleted after use.
        unsafe {
            if GetCursorInfo(ptr::addr_of_mut!(info)).is_err()
                || info.flags.0 & CURSOR_SHOWING.0 == 0
            {
                return false;
            }
            let mut icon = ICONINFO::default();
            let (hot_x, hot_y) =
                if GetIconInfo(info.hCursor.into(), ptr::addr_of_mut!(icon)).is_ok() {
                    if !icon.hbmMask.is_invalid() {
                        let _ = DeleteObject(icon.hbmMask.into());
                    }
                    if !icon.hbmColor.is_invalid() {
                        let _ = DeleteObject(icon.hbmColor.into());
                    }
                    (
                        i32::try_from(icon.xHotspot).unwrap_or(0),
                        i32::try_from(icon.yHotspot).unwrap_or(0),
                    )
                } else {
                    (0, 0)
                };
            DrawIconEx(
                self.memory,
                info.ptScreenPos.x - self.left - hot_x,
                info.ptScreenPos.y - self.top - hot_y,
                info.hCursor.into(),
                0,
                0,
                0,
                None,
                DI_NORMAL,
            )
            .is_ok()
        }
    }
}

impl Drop for GdiSession {
    fn drop(&mut self) {
        // SAFETY: restores and frees exactly the objects created in `new`.
        unsafe {
            SelectObject(self.memory, self.previous_object);
            let _ = DeleteObject(self.bitmap.into());
            let _ = DeleteDC(self.memory);
            ReleaseDC(None, self.screen);
        }
    }
}

// The raw DIB pointer is only used by the thread that owns the session.
unsafe impl Send for GdiSession {}
