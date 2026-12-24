//! Wake-on-LAN: the Teacher powers on Students it saw before, by MAC address
//! (docs/36_BATCH3_WIN7_WOL_PLAN.md). The Student must allow wake from its
//! network card (BIOS/UEFI and the adapter's power settings).
use anyhow::{Context, Result};
use std::net::{Ipv4Addr, SocketAddrV4, UdpSocket};

/// Parses `aa:bb:cc:dd:ee:ff` or `aa-bb-cc-dd-ee-ff`.
pub fn parse_mac(text: &str) -> Option<[u8; 6]> {
    let parts: Vec<&str> = text.trim().split([':', '-']).collect();
    if parts.len() != 6 {
        return None;
    }
    let mut mac = [0_u8; 6];
    for (byte, part) in mac.iter_mut().zip(parts) {
        if part.len() != 2 {
            return None;
        }
        *byte = u8::from_str_radix(part, 16).ok()?;
    }
    (mac != [0; 6] && mac != [0xff; 6]).then_some(mac)
}

/// Six 0xFF bytes, then the MAC sixteen times.
pub fn magic_packet(mac: [u8; 6]) -> [u8; 102] {
    let mut packet = [0xff_u8; 102];
    for chunk in packet[6..].chunks_exact_mut(6) {
        chunk.copy_from_slice(&mac);
    }
    packet
}

/// Sends a magic packet for each MAC to the subnet of `bind_ip` (ports 9 and
/// 7, three times, since UDP may drop one). Returns how many MACs were valid.
pub fn wake(bind_ip: Ipv4Addr, macs: &[String]) -> Result<usize> {
    let targets: Vec<[u8; 6]> = macs.iter().filter_map(|m| parse_mac(m)).collect();
    anyhow::ensure!(
        !targets.is_empty(),
        "No known network address for these computers"
    );
    let broadcast = platform::interface_details(bind_ip)
        .map_or(Ipv4Addr::BROADCAST, |(_, broadcast)| broadcast);
    let socket = UdpSocket::bind(SocketAddrV4::new(bind_ip, 0))
        .or_else(|_| UdpSocket::bind(SocketAddrV4::new(Ipv4Addr::UNSPECIFIED, 0)))
        .context("Cannot open a socket for Wake-on-LAN")?;
    socket.set_broadcast(true)?;
    for _ in 0..3 {
        for mac in &targets {
            let packet = magic_packet(*mac);
            for port in [9, 7] {
                socket.send_to(&packet, SocketAddrV4::new(broadcast, port))?;
                if broadcast != Ipv4Addr::BROADCAST {
                    let _ = socket.send_to(&packet, SocketAddrV4::new(Ipv4Addr::BROADCAST, port));
                }
            }
        }
    }
    tracing::info!(count = targets.len(), %broadcast, "Wake-on-LAN packets sent");
    Ok(targets.len())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_common_mac_formats_and_rejects_others() {
        assert_eq!(
            parse_mac("00:1A:2b:3c:4D:5e"),
            Some([0x00, 0x1a, 0x2b, 0x3c, 0x4d, 0x5e])
        );
        assert_eq!(
            parse_mac("00-1a-2b-3c-4d-5e"),
            Some([0x00, 0x1a, 0x2b, 0x3c, 0x4d, 0x5e])
        );
        assert_eq!(parse_mac("00:1a:2b:3c:4d"), None);
        assert_eq!(parse_mac("00:1a:2b:3c:4d:zz"), None);
        assert_eq!(parse_mac("00:00:00:00:00:00"), None);
        assert_eq!(parse_mac("ff:ff:ff:ff:ff:ff"), None);
    }

    #[test]
    fn magic_packet_is_sync_bytes_then_sixteen_macs() {
        let mac = [1, 2, 3, 4, 5, 6];
        let packet = magic_packet(mac);
        assert_eq!(&packet[..6], &[0xff; 6]);
        assert!(packet[6..].chunks(6).all(|c| c == mac));
        assert_eq!(packet[6..].len() / 6, 16);
    }
}
