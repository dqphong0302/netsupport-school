//! Isolated low-latency classroom audio transport (`docs/44_COMPLETION_PLAN.md`, M4).
//!
//! Audio runs on its own UDP port (`media_port + 10`) and bounded jitter buffer,
//! completely decoupled from the video capture/encode/render queues so enabling
//! audio can never increase video p95 latency.
use anyhow::{bail, Result};
use classroom_crypto::{Channel, ChannelKey, RoomKey};
use std::{
    collections::BTreeMap,
    net::{Ipv4Addr, SocketAddrV4},
};

/// Dynamic RTP payload type for Opus (48 kHz, 20 ms frames = 960 samples).
pub const OPUS_PAYLOAD_TYPE: u8 = 111;
/// Dynamic RTP payload type for uncompressed 48 kHz mono PCM16 fallback.
pub const PCM16_PAYLOAD_TYPE: u8 = 112;
pub const AUDIO_CLOCK_HZ: u32 = 48_000;
pub const AUDIO_FRAME_SAMPLES: u32 = 960;
/// Port offset from video `media_port` so video and audio sockets stay separate.
pub const AUDIO_PORT_OFFSET: u16 = 10;
/// Maximum buffered audio frames (4 * 20 ms = 80 ms bounded jitter budget).
pub const MAX_JITTER_FRAMES: usize = 4;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum AudioMode {
    Off,
    Announce,
    ShowWithAudio,
    ListenStudent,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum ShowTarget {
    /// Broadcast a specific display index (0 = primary, 1 = secondary, ...).
    Display(u32),
    /// Broadcast a single application window by title/process match.
    Application(String),
    /// Broadcast a designated group leader's screen to their group or class.
    GroupLeader { student_id: String, group: String },
    /// Replay a local MP4 recording to the class.
    RecordingReplay(std::path::PathBuf),
}

/// Compact RTP-compatible audio packet (12-byte header + Opus/PCM payload).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct AudioPacket {
    pub payload_type: u8,
    pub sequence: u16,
    pub timestamp: u32,
    pub ssrc: u32,
    pub payload: Vec<u8>,
}

impl AudioPacket {
    pub fn encode(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(12 + self.payload.len());
        out.push(0x80); // RTP v2
        out.push(self.payload_type & 0x7f);
        out.extend_from_slice(&self.sequence.to_be_bytes());
        out.extend_from_slice(&self.timestamp.to_be_bytes());
        out.extend_from_slice(&self.ssrc.to_be_bytes());
        out.extend_from_slice(&self.payload);
        out
    }

    pub fn decode(bytes: &[u8]) -> Result<Self> {
        if bytes.len() < 12 || (bytes[0] >> 6) != 2 {
            bail!("invalid RTP audio packet header");
        }
        Ok(Self {
            payload_type: bytes[1] & 0x7f,
            sequence: u16::from_be_bytes([bytes[2], bytes[3]]),
            timestamp: u32::from_be_bytes([bytes[4], bytes[5], bytes[6], bytes[7]]),
            ssrc: u32::from_be_bytes([bytes[8], bytes[9], bytes[10], bytes[11]]),
            payload: bytes[12..].to_vec(),
        })
    }

    /// Encrypt with the dedicated `Channel::Audio` key when security is active.
    pub fn seal(&self, key: Option<&ChannelKey>) -> Vec<u8> {
        let raw = self.encode();
        match key {
            Some(cipher) => cipher.seal(&raw),
            None => raw,
        }
    }

    pub fn open(bytes: &[u8], key: Option<&ChannelKey>) -> Result<Self> {
        match key {
            Some(cipher) => {
                let plain = cipher.open(bytes)?;
                Self::decode(&plain)
            }
            None => Self::decode(bytes),
        }
    }
}

/// Compute the multicast audio endpoint for a room, strictly distinct from video.
#[must_use]
pub fn audio_multicast_endpoint(teacher_ip: Ipv4Addr, video_media_port: u16) -> Option<SocketAddrV4> {
    let group = super::multicast::class_group(teacher_ip)?;
    Some(SocketAddrV4::new(
        group,
        video_media_port.saturating_add(AUDIO_PORT_OFFSET),
    ))
}

/// Derive the dedicated audio channel cipher from a room key.
pub fn derive_audio_key(room_key: &RoomKey) -> Result<ChannelKey> {
    Ok(room_key.channel(Channel::Audio)?)
}

/// Bounded audio jitter buffer: never exceeds `MAX_JITTER_FRAMES`, dropping the
/// oldest frame when full so playback stays low-latency.
#[derive(Default)]
pub struct AudioJitterBuffer {
    frames: BTreeMap<u16, AudioPacket>,
    pub dropped_oldest: u64,
}

impl AudioJitterBuffer {
    pub fn push(&mut self, packet: AudioPacket) {
        if self.frames.len() >= MAX_JITTER_FRAMES && !self.frames.contains_key(&packet.sequence) {
            if let Some(oldest) = self.frames.keys().next().copied() {
                self.frames.remove(&oldest);
                self.dropped_oldest += 1;
            }
        }
        self.frames.insert(packet.sequence, packet);
    }

    pub fn pop_next(&mut self) -> Option<AudioPacket> {
        let first = self.frames.keys().next().copied()?;
        self.frames.remove(&first)
    }

    #[must_use]
    pub fn len(&self) -> usize {
        self.frames.len()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn audio_packet_round_trips_plaintext_and_encrypted() {
        let pkt = AudioPacket {
            payload_type: OPUS_PAYLOAD_TYPE,
            sequence: 12,
            timestamp: 12 * AUDIO_FRAME_SAMPLES,
            ssrc: 0xAABB_CCDD,
            payload: vec![1, 2, 3, 4, 5],
        };
        let plain = AudioPacket::open(&pkt.seal(None), None).unwrap();
        assert_eq!(plain, pkt);

        let room = RoomKey::generate().unwrap();
        let key = derive_audio_key(&room).unwrap();
        let sealed = pkt.seal(Some(&key));
        assert_ne!(sealed.len(), pkt.encode().len());
        let opened = AudioPacket::open(&sealed, Some(&key)).unwrap();
        assert_eq!(opened, pkt);
    }

    #[test]
    fn audio_jitter_buffer_stays_bounded_and_drops_oldest() {
        let mut jb = AudioJitterBuffer::default();
        for seq in 0..8_u16 {
            jb.push(AudioPacket {
                payload_type: OPUS_PAYLOAD_TYPE,
                sequence: seq,
                timestamp: u32::from(seq) * AUDIO_FRAME_SAMPLES,
                ssrc: 1,
                payload: vec![seq as u8],
            });
        }
        assert_eq!(jb.len(), MAX_JITTER_FRAMES);
        assert_eq!(jb.dropped_oldest, 4);
        assert_eq!(jb.pop_next().unwrap().sequence, 4);
    }

    #[test]
    fn audio_endpoint_is_separate_from_video_port() {
        let ep = audio_multicast_endpoint(Ipv4Addr::new(10, 0, 55, 200), 48910).unwrap();
        assert_eq!(*ep.ip(), Ipv4Addr::new(239, 255, 55, 200));
        assert_eq!(ep.port(), 48920);
    }
}
