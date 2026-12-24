//! Student toolbar (`NetSupport` School v11 \[M258\], `docs/37_BATCH4_LESSON_PLAN.md`):
//! a thin always-on-top bar along the top of the screen with the lesson, the
//! time left and the Student's reward stars, plus Help and Message buttons.
//! Shown only while the Teacher runs a lesson or has given stars; hidden
//! during a full-screen presentation or lock.
use super::dashboard_view::Canvas;
use anyhow::Result;
use minifb::{MouseButton, MouseMode, Window, WindowOptions};
use serde_json::Value;
use std::time::{Duration, Instant};

const HEIGHT: usize = 30;
const BACKGROUND: u32 = 0x001f_3a5f;
const TEXT: u32 = 0x00f1_f5f9;
const STAR: u32 = 0x00fa_b005;
const BUTTON: u32 = 0x002b_6cb0;
const BUTTON_W: usize = 120;
const PX: u16 = 13;
/// Redraws once a second so the time left stays current.
const REDRAW: Duration = Duration::from_secs(1);

/// What the Student pressed on the toolbar.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Action {
    Help,
    Chat,
}

#[derive(Default)]
pub struct StudentToolbar {
    bar: Option<Bar>,
    retry: Option<Instant>,
}

struct Bar {
    window: Window,
    canvas: Canvas,
    width: usize,
    content: Value,
    last_draw: Instant,
    was_down: bool,
}

impl StudentToolbar {
    /// Shows, updates or hides the bar; returns a button the Student pressed.
    pub fn pump(&mut self, content: &Value, hidden: bool) -> Option<Action> {
        if content.is_null() || hidden {
            self.bar = None;
            return None;
        }
        if self.bar.is_none() {
            if self
                .retry
                .is_some_and(|at| at.elapsed() < Duration::from_secs(5))
            {
                return None;
            }
            match Bar::open() {
                Ok(bar) => self.bar = Some(bar),
                Err(error) => {
                    tracing::warn!(%error, "Could not show the Student toolbar");
                    self.retry = Some(Instant::now());
                    return None;
                }
            }
        }
        let bar = self.bar.as_mut()?;
        match bar.pump(content) {
            Ok(action) => action,
            Err(error) => {
                tracing::warn!(%error, "Student toolbar closed");
                self.bar = None;
                None
            }
        }
    }
}

impl Bar {
    fn open() -> Result<Self> {
        let mut window = Window::new(
            "Classroom toolbar",
            640,
            HEIGHT,
            WindowOptions {
                visible: false,
                topmost: true,
                resize: false,
                borderless: true,
                title: false,
                ..Default::default()
            },
        )?;
        window.set_target_fps(0);
        let [left, top, width, _] = window.work_area();
        let width = usize::try_from(width).unwrap_or(1280).max(320);
        window.resize_notification(width, HEIGHT)?;
        window.set_outer_origin(left, top);
        let mut bar = Self {
            window,
            canvas: Canvas::new(width, HEIGHT),
            width,
            content: Value::Null,
            last_draw: Instant::now(),
            was_down: false,
        };
        bar.present()?;
        bar.window.set_visible(true);
        Ok(bar)
    }

    fn pump(&mut self, content: &Value) -> Result<Option<Action>> {
        anyhow::ensure!(self.window.is_open(), "toolbar window closed");
        if *content != self.content || self.last_draw.elapsed() >= REDRAW {
            content.clone_into(&mut self.content);
            self.present()?;
        } else {
            self.window.update();
        }
        let down = self.window.get_mouse_down(MouseButton::Left);
        let clicked = self.was_down && !down;
        self.was_down = down;
        if !clicked {
            return Ok(None);
        }
        let Some((x, _)) = self.window.get_mouse_pos(MouseMode::Discard) else {
            return Ok(None);
        };
        #[allow(clippy::cast_precision_loss)]
        let chat_left = (self.width - BUTTON_W - 6) as f32;
        #[allow(clippy::cast_precision_loss)]
        let help_left = (self.width - 2 * BUTTON_W - 12) as f32;
        Ok(if x >= chat_left {
            Some(Action::Chat)
        } else if x >= help_left {
            Some(Action::Help)
        } else {
            None
        })
    }

    fn present(&mut self) -> Result<()> {
        self.canvas.set_density(self.window.backing_scale());
        self.draw();
        self.window.update_with_buffer(
            &self.canvas.pixels,
            self.canvas.pixel_width(),
            self.canvas.pixel_height(),
        )?;
        self.last_draw = Instant::now();
        Ok(())
    }

    fn draw(&mut self) {
        let width = self.width;
        let summary = summary(&self.content, media_core::unix_us() / 1000);
        let stars = self.content["stars"].as_u64().unwrap_or(0);
        let c = &mut self.canvas;
        c.fill_rect([0, 0, width, HEIGHT], BACKGROUND);
        let mut x = 10;
        if stars > 0 {
            let label = format!("★ {stars}");
            c.text_bold(x, 8, &label, STAR, PX);
            x += c.text_width_px(&label, PX) + 16;
        }
        let room = (width - 2 * BUTTON_W - 30).saturating_sub(x);
        let mut line = summary;
        while !line.is_empty() && c.text_width_px(&line, PX) > room {
            line.pop();
        }
        c.text_px(x, 8, &line, TEXT, PX);
        for (i, label) in ["Ask for help", "Message teacher"].iter().enumerate() {
            let left = width - (2 - i) * (BUTTON_W + 6);
            c.round_rect([left, 4, BUTTON_W, HEIGHT - 8], 4, BUTTON);
            let w = c.text_width_px(label, 12);
            c.text_px(left + (BUTTON_W.saturating_sub(w)) / 2, 8, label, TEXT, 12);
        }
    }
}

/// One line: class · teacher · objectives · time left.
fn summary(content: &Value, now_ms: u64) -> String {
    let mut parts: Vec<String> = ["title", "teacher", "objectives"]
        .iter()
        .filter_map(|key| content[*key].as_str())
        .filter(|s| !s.is_empty())
        .map(str::to_owned)
        .collect();
    if let Some(ends) = content["ends_ms"].as_u64().filter(|e| *e > 0) {
        let left = ends.saturating_sub(now_ms).div_ceil(60_000);
        parts.push(if left == 0 {
            "Lesson time is over".into()
        } else {
            format!("{left} min left")
        });
    }
    if let Some(web) = content["web_status"].as_str().filter(|s| !s.is_empty() && *s != "open") {
        parts.push(format!("Web: {web}"));
    }
    if let Some(app) = content["app_status"].as_str().filter(|s| !s.is_empty() && *s != "open") {
        parts.push(format!("Apps: {app}"));
    }
    if content["print_blocked"].as_bool() == Some(true) {
        parts.push("Print: blocked".into());
    }
    if content["audio_muted"].as_bool() == Some(true) {
        parts.push("Audio: muted".into());
    }
    if let Some(res) = content["resources_count"].as_u64().filter(|n| *n > 0) {
        parts.push(format!("Resources: {res}"));
    }
    if let Some(work) = content["active_work"].as_str().filter(|s| !s.is_empty()) {
        parts.push(format!("Work: {work}"));
    }
    parts.join("  ·  ")
}

#[cfg(test)]
mod tests {
    use super::summary;
    use serde_json::json;

    #[test]
    fn summary_lists_lesson_fields_and_minutes_left() {
        let lesson =
            json!({"title":"Networks","teacher":"Ms Lan","objectives":"","ends_ms":600_000});
        assert_eq!(summary(&lesson, 0), "Networks  ·  Ms Lan  ·  10 min left");
        assert_eq!(
            summary(&lesson, 599_000),
            "Networks  ·  Ms Lan  ·  1 min left"
        );
        assert_eq!(
            summary(&lesson, 700_000),
            "Networks  ·  Ms Lan  ·  Lesson time is over"
        );
        assert_eq!(summary(&json!({"stars":2}), 0), "");
    }

    #[test]
    fn summary_shows_policy_resources_and_work_indicators() {
        let state = json!({
            "title": "Lab 1",
            "web_status": "blocked",
            "app_status": "limited",
            "print_blocked": true,
            "audio_muted": true,
            "resources_count": 3,
            "active_work": "Quiz 1"
        });
        let text = summary(&state, 0);
        assert!(text.contains("Web: blocked"));
        assert!(text.contains("Apps: limited"));
        assert!(text.contains("Print: blocked"));
        assert!(text.contains("Audio: muted"));
        assert!(text.contains("Resources: 3"));
        assert!(text.contains("Work: Quiz 1"));
    }
}
