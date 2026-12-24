//! Symmetric protection for classroom channels.
//!
//! One 32-byte room key is shared by the Teacher and its Students. Each channel
//! derives its own AES-256-GCM key with HKDF-SHA256, so a nonce can never be
//! reused across two channels. A record on the wire is
//! `salt(8) || counter(4) || ciphertext || tag(16)`; the 96-bit nonce is
//! `salt || counter` and it travels with the record, so no handshake or shared
//! counter state is needed. The salt is random per `ChannelKey`, the counter
//! increments for every record, and a record is therefore unique per key even
//! after a restart.
use base64::{engine::general_purpose::STANDARD, Engine};
use ring::{
    aead::{Aad, LessSafeKey, Nonce, UnboundKey, AES_256_GCM, NONCE_LEN},
    digest::{digest, SHA256},
    hkdf::{KeyType, Prk, Salt, HKDF_SHA256},
    pbkdf2,
    rand::{SecureRandom, SystemRandom},
};
use std::num::NonZeroU32;
use std::sync::atomic::{AtomicU32, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};
use thiserror::Error;

pub const KEY_BYTES: usize = 32;
pub const TAG_BYTES: usize = 16;
pub const SALT_BYTES: usize = 8;
/// Bytes added to a plaintext record by [`ChannelKey::seal`].
pub const OVERHEAD: usize = SALT_BYTES + 4 + TAG_BYTES;

#[derive(Debug, Error)]
pub enum CryptoError {
    #[error("room key must be {KEY_BYTES} bytes")]
    KeyLength,
    #[error("invalid room key encoding")]
    KeyEncoding,
    #[error("room-key encryption failed")]
    Seal,
    #[error("room-key record is too short")]
    ShortRecord,
    #[error("room-key record failed authentication")]
    Open,
    #[error("secure random unavailable")]
    Random,
    #[error("pairing code expired")]
    PairingExpired,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Channel {
    Control,
    Monitoring,
    Tools,
    Media,
    Feedback,
    Pointer,
    Audio,
}
impl Channel {
    const fn label(self) -> &'static [u8] {
        match self {
            Self::Control => b"classroom/control",
            Self::Monitoring => b"classroom/monitoring",
            Self::Tools => b"classroom/tools",
            Self::Media => b"classroom/media",
            Self::Feedback => b"classroom/feedback",
            Self::Pointer => b"classroom/pointer",
            Self::Audio => b"classroom/audio",
        }
    }
}

struct Aes256;
impl KeyType for Aes256 {
    fn len(&self) -> usize {
        KEY_BYTES
    }
}

#[derive(Clone)]
pub struct RoomKey([u8; KEY_BYTES]);
impl RoomKey {
    /// # Errors
    /// Returns an error when the system random source is unavailable.
    pub fn generate() -> Result<Self, CryptoError> {
        let mut key = [0_u8; KEY_BYTES];
        SystemRandom::new()
            .fill(&mut key)
            .map_err(|_| CryptoError::Random)?;
        Ok(Self(key))
    }
    /// # Errors
    /// Returns an error when the text is not base64 for exactly 32 bytes.
    pub fn from_base64(text: &str) -> Result<Self, CryptoError> {
        let bytes = STANDARD
            .decode(text.trim())
            .map_err(|_| CryptoError::KeyEncoding)?;
        Self::from_bytes(&bytes)
    }
    /// # Errors
    /// Returns an error unless `bytes` is exactly 32 bytes.
    pub fn from_bytes(bytes: &[u8]) -> Result<Self, CryptoError> {
        let key: [u8; KEY_BYTES] = bytes.try_into().map_err(|_| CryptoError::KeyLength)?;
        Ok(Self(key))
    }
    #[must_use]
    pub fn to_base64(&self) -> String {
        STANDARD.encode(self.0)
    }
    /// Short public identifier so a Teacher and a Student can be compared by a
    /// human without exposing the key.
    #[must_use]
    pub fn fingerprint(&self) -> String {
        let hash = digest(&SHA256, &self.0);
        hash.as_ref()[..4]
            .iter()
            .map(|b| format!("{b:02x}"))
            .collect()
    }
    /// Derive the key for one channel.
    ///
    /// # Errors
    /// Returns an error if HKDF rejects the inputs (it does not for fixed ones).
    pub fn channel(&self, channel: Channel) -> Result<ChannelKey, CryptoError> {
        let salt = Salt::new(HKDF_SHA256, b"classroom-v1");
        let prk: Prk = salt.extract(&self.0);
        let info = [channel.label()];
        let okm = prk
            .expand(&info, Aes256)
            .map_err(|_| CryptoError::KeyEncoding)?;
        let mut derived = [0_u8; KEY_BYTES];
        okm.fill(&mut derived)
            .map_err(|_| CryptoError::KeyEncoding)?;
        let unbound =
            UnboundKey::new(&AES_256_GCM, &derived).map_err(|_| CryptoError::KeyEncoding)?;
        let mut salt = [0_u8; SALT_BYTES];
        SystemRandom::new()
            .fill(&mut salt)
            .map_err(|_| CryptoError::Random)?;
        Ok(ChannelKey {
            key: LessSafeKey::new(unbound),
            salt,
            counter: AtomicU32::new(0),
        })
    }
}

/// AES-256-GCM for one channel. Cheap to share: sealing only needs `&self`.
pub struct ChannelKey {
    key: LessSafeKey,
    salt: [u8; SALT_BYTES],
    counter: AtomicU32,
}
impl std::fmt::Debug for ChannelKey {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ChannelKey").finish_non_exhaustive()
    }
}
impl ChannelKey {
    /// Encrypt one record and prepend its nonce.
    ///
    /// # Panics
    /// Panics only on an impossible AEAD failure (valid key, bounded input).
    #[must_use]
    pub fn seal(&self, plaintext: &[u8]) -> Vec<u8> {
        let counter = self.counter.fetch_add(1, Ordering::Relaxed);
        let mut nonce = [0_u8; NONCE_LEN];
        nonce[..SALT_BYTES].copy_from_slice(&self.salt);
        nonce[SALT_BYTES..].copy_from_slice(&counter.to_be_bytes());
        let mut body = Vec::with_capacity(plaintext.len() + TAG_BYTES);
        body.extend_from_slice(plaintext);
        self.key
            .seal_in_place_append_tag(Nonce::assume_unique_for_key(nonce), Aad::empty(), &mut body)
            .expect("AES-256-GCM seal with a valid key");
        let mut out = Vec::with_capacity(SALT_BYTES + 4 + body.len());
        out.extend_from_slice(&nonce);
        out.extend_from_slice(&body);
        out
    }
    /// Decrypt one record produced by [`ChannelKey::seal`] on the same channel key.
    ///
    /// # Errors
    /// Returns an error for a short, corrupt, or foreign record.
    pub fn open(&self, record: &[u8]) -> Result<Vec<u8>, CryptoError> {
        if record.len() < OVERHEAD {
            return Err(CryptoError::ShortRecord);
        }
        let (nonce, body) = record.split_at(SALT_BYTES + 4);
        let nonce: [u8; NONCE_LEN] = nonce.try_into().map_err(|_| CryptoError::ShortRecord)?;
        let mut body = body.to_vec();
        let plain = self
            .key
            .open_in_place(Nonce::assume_unique_for_key(nonce), Aad::empty(), &mut body)
            .map_err(|_| CryptoError::Open)?;
        Ok(plain.to_vec())
    }
}

/// PBKDF2-HMAC-SHA256 iteration count for short-lived room pairing codes.
const PAIRING_ITERATIONS: u32 = 100_000;
const PAIRING_SALT_BYTES: usize = 16;

/// Short-lived encrypted envelope carrying a `RoomKey` protected by a 6-digit
/// room pairing code so unauthenticated HTTP downloads never expose the raw key.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PairingEnvelope {
    pub salt: [u8; PAIRING_SALT_BYTES],
    pub nonce: [u8; NONCE_LEN],
    pub expires_unix: u64,
    pub ciphertext: Vec<u8>,
}

/// Generate a random 6-digit numeric pairing code formatted as `XXX-XXX`.
///
/// # Errors
/// Returns an error if the OS CSPRNG is unavailable.
pub fn generate_pairing_code() -> Result<String, CryptoError> {
    let mut raw = [0_u8; 4];
    SystemRandom::new()
        .fill(&mut raw)
        .map_err(|_| CryptoError::Random)?;
    let num = u32::from_be_bytes(raw) % 1_000_000;
    Ok(format!("{:03}-{:03}", num / 1000, num % 1000))
}

fn normalize_code(code: &str) -> String {
    code.chars().filter(char::is_ascii_alphanumeric).collect()
}

fn derive_pairing_key(code: &str, salt: &[u8; PAIRING_SALT_BYTES]) -> [u8; KEY_BYTES] {
    let clean = normalize_code(code);
    let mut out = [0_u8; KEY_BYTES];
    pbkdf2::derive(
        pbkdf2::PBKDF2_HMAC_SHA256,
        NonZeroU32::new(PAIRING_ITERATIONS).unwrap(),
        salt,
        clean.as_bytes(),
        &mut out,
    );
    out
}

/// Seal `room_key` under a short-lived `code` with a TTL in seconds.
///
/// # Errors
/// Returns an error on RNG or AEAD failure.
pub fn seal_room_key_with_code(
    room_key: &RoomKey,
    code: &str,
    ttl_seconds: u64,
) -> Result<PairingEnvelope, CryptoError> {
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs();
    seal_room_key_at(room_key, code, now.saturating_add(ttl_seconds))
}

/// Seal `room_key` with an explicit Unix expiry timestamp.
///
/// # Errors
/// Returns an error on RNG or AEAD failure.
pub fn seal_room_key_at(
    room_key: &RoomKey,
    code: &str,
    expires_unix: u64,
) -> Result<PairingEnvelope, CryptoError> {
    let rng = SystemRandom::new();
    let mut salt = [0_u8; PAIRING_SALT_BYTES];
    let mut nonce = [0_u8; NONCE_LEN];
    rng.fill(&mut salt).map_err(|_| CryptoError::Random)?;
    rng.fill(&mut nonce).map_err(|_| CryptoError::Random)?;
    let derived = derive_pairing_key(code, &salt);
    let key = LessSafeKey::new(
        UnboundKey::new(&AES_256_GCM, &derived).map_err(|_| CryptoError::Seal)?,
    );
    let aad = expires_unix.to_be_bytes();
    let mut body = room_key.0.to_vec();
    key.seal_in_place_append_tag(
        Nonce::assume_unique_for_key(nonce),
        Aad::from(&aad),
        &mut body,
    )
    .map_err(|_| CryptoError::Seal)?;
    Ok(PairingEnvelope {
        salt,
        nonce,
        expires_unix,
        ciphertext: body,
    })
}

/// Open a [`PairingEnvelope`] using `code`, checking expiry against `now_unix`.
///
/// # Errors
/// Returns `PairingExpired` if expired, or `Open` if the code or MAC is wrong.
pub fn open_room_key_with_code(
    envelope: &PairingEnvelope,
    code: &str,
    now_unix: u64,
) -> Result<RoomKey, CryptoError> {
    if now_unix > envelope.expires_unix {
        return Err(CryptoError::PairingExpired);
    }
    let derived = derive_pairing_key(code, &envelope.salt);
    let key = LessSafeKey::new(
        UnboundKey::new(&AES_256_GCM, &derived).map_err(|_| CryptoError::Open)?,
    );
    let aad = envelope.expires_unix.to_be_bytes();
    let mut body = envelope.ciphertext.clone();
    let plain = key
        .open_in_place(
            Nonce::assume_unique_for_key(envelope.nonce),
            Aad::from(&aad),
            &mut body,
        )
        .map_err(|_| CryptoError::Open)?;
    RoomKey::from_bytes(plain)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn key() -> RoomKey {
        RoomKey::from_bytes(&[7_u8; KEY_BYTES]).unwrap()
    }

    #[test]
    fn round_trip_and_overhead() {
        let c = key().channel(Channel::Media).unwrap();
        let plain = b"frame bytes";
        let sealed = c.seal(plain);
        assert_eq!(sealed.len(), plain.len() + OVERHEAD);
        assert_ne!(&sealed[12..12 + plain.len()], plain.as_slice());
        assert_eq!(c.open(&sealed).unwrap(), plain);
    }

    #[test]
    fn wrong_key_and_tamper_are_rejected() {
        let a = key().channel(Channel::Tools).unwrap();
        let b = RoomKey::from_bytes(&[9_u8; KEY_BYTES])
            .unwrap()
            .channel(Channel::Tools)
            .unwrap();
        let sealed = a.seal(b"command");
        assert!(b.open(&sealed).is_err());
        let mut bad = sealed.clone();
        let last = bad.len() - 1;
        bad[last] ^= 1;
        assert!(a.open(&bad).is_err());
    }

    #[test]
    fn channels_and_records_never_repeat_a_nonce() {
        let room = key();
        let media = room.channel(Channel::Media).unwrap();
        let tools = room.channel(Channel::Tools).unwrap();
        let mut seen = std::collections::HashSet::new();
        for _ in 0..1000 {
            let record = media.seal(b"x");
            assert!(seen.insert(record[..12].to_vec()), "nonce repeated");
        }
        assert!(tools.open(&media.seal(b"x")).is_err());
    }

    #[test]
    fn fingerprint_and_base64_round_trip() {
        let key = key();
        assert_eq!(key.fingerprint().len(), 8);
        assert_eq!(
            RoomKey::from_base64(&key.to_base64())
                .unwrap()
                .fingerprint(),
            key.fingerprint()
        );
        assert!(RoomKey::from_base64("bad").is_err());
    }

    #[test]
    fn room_code_pairing_round_trip_wrong_code_and_expiry() {
        let room = RoomKey::generate().unwrap();
        let code = generate_pairing_code().unwrap();
        assert_eq!(code.len(), 7);
        assert_eq!(&code[3..4], "-");
        let env = seal_room_key_at(&room, &code, 1_800_000_000).unwrap();
        let opened = open_room_key_with_code(&env, &code.replace('-', ""), 1_799_999_900).unwrap();
        assert_eq!(opened.fingerprint(), room.fingerprint());
        assert!(matches!(
            open_room_key_with_code(&env, "000-000", 1_799_999_900),
            Err(CryptoError::Open)
        ));
        assert!(matches!(
            open_room_key_with_code(&env, &code, 1_800_000_001),
            Err(CryptoError::PairingExpired)
        ));
    }
}
