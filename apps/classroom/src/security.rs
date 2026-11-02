//! Process-wide room keys for the classroom channels.
//!
//! One room key is derived once at startup; each channel gets its own AES-GCM
//! key. Connection helpers read these instead of threading a cipher through
//! every signature. When `security.mode` is `off` nothing is installed and all
//! framing stays plaintext.
use anyhow::{Context, Result};
use classroom_config::Config;
use classroom_crypto::{Channel, ChannelKey, RoomKey};
use std::sync::{Arc, OnceLock};

pub struct Keys {
    control: Arc<ChannelKey>,
    monitoring: Arc<ChannelKey>,
    tools: Arc<ChannelKey>,
    media: Arc<ChannelKey>,
    feedback: Arc<ChannelKey>,
    pointer: Arc<ChannelKey>,
}
static KEYS: OnceLock<Keys> = OnceLock::new();

pub fn install(config: &Config) -> Result<()> {
    if config.security.mode == "off" {
        return Ok(());
    }
    let room =
        RoomKey::from_base64(&config.security.room_key).context("security.room_key is invalid")?;
    let keys = Keys {
        control: Arc::new(room.channel(Channel::Control)?),
        monitoring: Arc::new(room.channel(Channel::Monitoring)?),
        tools: Arc::new(room.channel(Channel::Tools)?),
        media: Arc::new(room.channel(Channel::Media)?),
        feedback: Arc::new(room.channel(Channel::Feedback)?),
        pointer: Arc::new(room.channel(Channel::Pointer)?),
    };
    control_transport::install_cipher(Arc::clone(&keys.control));
    control_transport::require_secure(config.security.requires_secure_peer());
    tracing::info!(key = %room.fingerprint(), mode = %config.security.mode, "classroom channel encryption enabled");
    let _ = KEYS.set(keys);
    Ok(())
}

pub fn control() -> Option<&'static Arc<ChannelKey>> {
    KEYS.get().map(|k| &k.control)
}
pub fn monitoring() -> Option<&'static Arc<ChannelKey>> {
    KEYS.get().map(|k| &k.monitoring)
}
pub fn tools() -> Option<&'static Arc<ChannelKey>> {
    KEYS.get().map(|k| &k.tools)
}
pub fn media() -> Option<&'static Arc<ChannelKey>> {
    KEYS.get().map(|k| &k.media)
}
pub fn feedback() -> Option<&'static Arc<ChannelKey>> {
    KEYS.get().map(|k| &k.feedback)
}
pub fn pointer() -> Option<&'static Arc<ChannelKey>> {
    KEYS.get().map(|k| &k.pointer)
}
