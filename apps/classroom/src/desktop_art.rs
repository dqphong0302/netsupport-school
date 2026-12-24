//! Drawn artwork embedded in the executable: tray icons and the lock picture.
//! Embedding keeps the Student a single portable file with no asset folder.
use anyhow::{Context, Result};
use std::sync::{
    atomic::{AtomicU8, Ordering},
    Arc,
};

/// What the Teacher is doing with this Student's screen right now, shared by
/// the observation worker (writer) and the tray (reader).
#[derive(Clone, Default)]
pub struct ScreenUse(Arc<AtomicU8>);
impl ScreenUse {
    pub fn set(&self, viewed: bool, controlled: bool) {
        let value = if controlled { 2 } else { u8::from(viewed) };
        self.0.store(value, Ordering::Release);
    }
    fn get(&self) -> u8 {
        self.0.load(Ordering::Acquire)
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum TrayState {
    Disconnected,
    Connected,
    Viewed,
    Controlled,
    Locked,
}
impl TrayState {
    /// The most restrictive state wins. A lock outlives a short network loss,
    /// so it is shown even while reconnecting.
    pub fn of(connected: bool, locked: bool, screen: &ScreenUse) -> Self {
        match (locked, screen.get()) {
            (true, _) => Self::Locked,
            (_, 2) => Self::Controlled,
            (_, 1) => Self::Viewed,
            _ if connected => Self::Connected,
            _ => Self::Disconnected,
        }
    }
}

macro_rules! tray_sizes {
    ($name:literal) => {
        [
            include_bytes!(concat!("../assets/student/tray/tray_", $name, ".png")).as_slice(),
            include_bytes!(concat!(
                "../assets/student/tray/sizes/20/tray_",
                $name,
                ".png"
            )),
            include_bytes!(concat!(
                "../assets/student/tray/sizes/24/tray_",
                $name,
                ".png"
            )),
            include_bytes!(concat!(
                "../assets/student/tray/sizes/32/tray_",
                $name,
                ".png"
            )),
        ]
    };
}
const TEACHER: [&[u8]; 2] = [
    include_bytes!("../../../packaging/macos/png/16/app_teacher.png"),
    include_bytes!("../../../packaging/macos/png/32/app_teacher.png"),
];
const LOCKED: &[u8] = include_bytes!("../assets/student/screens/screen_locked.png");

/// Straight-alpha RGBA picture.
pub struct Picture {
    pub rgba: Vec<u8>,
    pub width: u32,
    pub height: u32,
}

fn decode(bytes: &[u8]) -> Result<Picture> {
    let mut decoder = png::Decoder::new(std::io::Cursor::new(bytes));
    decoder.set_transformations(png::Transformations::normalize_to_color8());
    let mut reader = decoder.read_info()?;
    let mut data = vec![0; reader.output_buffer_size()];
    let info = reader.next_frame(&mut data)?;
    data.truncate(info.buffer_size());
    let rgba = match info.color_type {
        png::ColorType::Rgba => data,
        png::ColorType::Rgb => data
            .chunks_exact(3)
            .flat_map(|p| [p[0], p[1], p[2], 255])
            .collect(),
        other => anyhow::bail!("unsupported artwork colour type {other:?}"),
    };
    Ok(Picture {
        rgba,
        width: info.width,
        height: info.height,
    })
}

/// Smallest embedded size that covers `pixels`, or the largest one.
fn pick(sizes: &[&[u8]], widths: &[u32], pixels: u32) -> Result<Picture> {
    let index = widths
        .iter()
        .position(|w| *w >= pixels)
        .unwrap_or(sizes.len() - 1);
    decode(sizes.get(index).context("artwork size missing")?)
}
pub fn teacher_tray(pixels: u32) -> Result<Picture> {
    pick(&TEACHER, &[16, 32], pixels)
}
pub fn student_tray(state: TrayState, pixels: u32) -> Result<Picture> {
    let sizes = match state {
        TrayState::Disconnected => tray_sizes!("disconnected"),
        TrayState::Connected => tray_sizes!("connected"),
        TrayState::Viewed => tray_sizes!("viewed"),
        TrayState::Controlled => tray_sizes!("controlled"),
        TrayState::Locked => tray_sizes!("locked"),
    };
    pick(&sizes, &[16, 20, 24, 32], pixels)
}

/// The lock picture as `0RGB` pixels for a `width` x `height` screen. It is
/// scaled by height and centred, so the padlock is never stretched or cut. A
/// narrower desktop crops the sides; on a wider one (two monitors) the picture
/// continues mirrored while fading into plain dark blue.
pub fn lock_background(width: usize, height: usize) -> Result<Vec<u32>> {
    let art = decode(LOCKED)?;
    Ok(fit_height(&art, width, height))
}

/// Colour far outside the picture, and the distance in picture pixels over
/// which it takes over: well short of the mirrored padlock (760 pixels away).
const SIDES: [u32; 3] = [4, 34, 92];
const FADE: f32 = 640.0;

#[allow(
    clippy::cast_precision_loss,
    clippy::cast_possible_truncation,
    clippy::cast_sign_loss
)]
fn fit_height(art: &Picture, width: usize, height: usize) -> Vec<u32> {
    let (aw, ah) = (art.width as usize, art.height as usize);
    let scale = ah as f32 / height.max(1) as f32;
    // Source index pair and 0..=256 blend weight for one destination position.
    let sample = |position: f32, limit: usize| {
        let p = position.clamp(0.0, (limit - 1) as f32);
        let low = p as usize;
        (
            low,
            (low + 1).min(limit - 1),
            ((p - low as f32) * 256.0) as u32,
        )
    };
    // The outermost columns of the artwork are darker; mirror just inside them.
    let (first, last) = (8.0, (aw - 9) as f32);
    let columns: Vec<_> = (0..width)
        .map(|x| {
            let from_centre = x as f32 + 0.5 - width as f32 / 2.0;
            let position = from_centre * scale + aw as f32 / 2.0 - 0.5;
            let beyond = (first - position).max(position - last).max(0.0);
            let mirrored = if position < first {
                first + beyond
            } else if beyond > 0.0 {
                last - beyond
            } else {
                position
            };
            let keep = 256 - (beyond / FADE * 256.0).min(256.0) as u32;
            (sample(mirrored, aw), keep)
        })
        .collect();
    let mut out = Vec::with_capacity(width * height);
    for y in 0..height {
        let (y0, y1, fy) = sample((y as f32 + 0.5) * scale - 0.5, ah);
        for &((x0, x1, fx), keep) in &columns {
            let channel = |c: usize| {
                let at = |x: usize, y: usize| u32::from(art.rgba[(y * aw + x) * 4 + c]);
                let top = at(x0, y0) * (256 - fx) + at(x1, y0) * fx;
                let bottom = at(x0, y1) * (256 - fx) + at(x1, y1) * fx;
                let value = (top * (256 - fy) + bottom * fy) >> 16;
                (value * keep + SIDES[c] * (256 - keep)) >> 8
            };
            out.push(channel(0) << 16 | channel(1) << 8 | channel(2));
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_tray_icon_decodes_at_the_requested_size() {
        for state in [
            TrayState::Disconnected,
            TrayState::Connected,
            TrayState::Viewed,
            TrayState::Controlled,
            TrayState::Locked,
        ] {
            for (asked, got) in [(16, 16), (18, 20), (24, 24), (32, 32), (48, 32)] {
                let icon = student_tray(state, asked).unwrap();
                assert_eq!((icon.width, icon.height), (got, got), "{state:?}");
                assert_eq!(icon.rgba.len(), (got * got * 4) as usize);
            }
        }
        assert_eq!(teacher_tray(16).unwrap().width, 16);
        assert_eq!(teacher_tray(20).unwrap().width, 32);
    }

    #[test]
    fn tray_state_shows_the_most_restrictive_condition() {
        let screen = ScreenUse::default();
        assert_eq!(
            TrayState::of(false, false, &screen),
            TrayState::Disconnected
        );
        assert_eq!(TrayState::of(true, false, &screen), TrayState::Connected);
        screen.set(true, false);
        assert_eq!(TrayState::of(true, false, &screen), TrayState::Viewed);
        screen.set(true, true);
        assert_eq!(TrayState::of(true, false, &screen), TrayState::Controlled);
        assert_eq!(TrayState::of(false, true, &screen), TrayState::Locked);
        screen.set(false, false);
        assert_eq!(TrayState::of(true, false, &screen), TrayState::Connected);
    }

    #[test]
    fn lock_picture_keeps_the_padlock_centred_on_any_desktop_shape() {
        // Gold body of the padlock, left of the keyhole.
        let gold = |pixels: &[u32], w: usize, h: usize| {
            let p = pixels[h * 45 / 100 * w + w / 2 - h * 10 / 100];
            (p >> 16) > 150 && (p & 255) < 160
        };
        for (w, h) in [
            (1920, 1080),
            (1366, 768),
            (3840, 1080),
            (1080, 1920),
            (1024, 768),
        ] {
            let pixels = lock_background(w, h).unwrap();
            assert_eq!(pixels.len(), w * h);
            assert!(gold(&pixels, w, h), "{w}x{h}");
            // No seam where the picture ends: neighbours differ only slightly.
            let row = &pixels[h / 4 * w..(h / 4 + 1) * w];
            let edge = w.saturating_sub(h * 16 / 9) / 2;
            if edge > 0 {
                for shift in [0, 8, 16] {
                    let at = |x: usize| (row[x] >> shift) & 255;
                    assert!(at(edge - 2).abs_diff(at(edge + 2)) < 12, "{w}x{h}");
                }
            }
        }
    }
}
