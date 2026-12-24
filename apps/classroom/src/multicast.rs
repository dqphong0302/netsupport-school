//! Class Show over IP multicast (`docs/39_BANDWIDTH_150_PCS.md`, B1).
//!
//! The Teacher sends each RTP packet once to the room's group instead of once
//! per Student, so 150 Students cost about as much as one. Each Student joins
//! the group on its existing media socket; repair (NACK) stays unicast to the
//! Student that asked. A Student whose receiver reports stop growing while
//! multicast packets go out (a switch that drops multicast, Wi-Fi) is moved
//! back to its own unicast copy.
use std::{
    collections::HashMap,
    net::{Ipv4Addr, UdpSocket},
    time::{Duration, Instant},
};

/// Without progress for this long while packets were sent, a Student falls
/// back to unicast. Receiver reports arrive about once a second.
const STALL: Duration = Duration::from_secs(3);
/// Multicast packets that must have gone out before a stall counts.
const MIN_PACKETS: u64 = 10;

/// The room's group: `239.255.<third>.<fourth>` of the Teacher address, so
/// neighbouring rooms on one network do not receive each other's Show.
/// Administratively scoped and sent with TTL 1: it never leaves the subnet.
pub fn class_group(teacher_ip: Ipv4Addr) -> Option<Ipv4Addr> {
    let [_, _, third, fourth] = teacher_ip.octets();
    (!teacher_ip.is_unspecified() && !teacher_ip.is_loopback())
        .then(|| Ipv4Addr::new(239, 255, third, fourth))
}

/// Joins the group a presentation announces; `None` when it announces none
/// or the join fails (the Teacher then falls back to unicast for us).
pub fn join(socket: &UdpSocket, group: u32, interface: Ipv4Addr) -> Option<Ipv4Addr> {
    let group = Ipv4Addr::from(group);
    if !group.is_multicast() {
        return None;
    }
    match socket.join_multicast_v4(&group, &interface) {
        Ok(()) => {
            tracing::info!(%group, %interface, "student joined class multicast group");
            Some(group)
        }
        Err(error) => {
            tracing::warn!(%group, %interface, %error, "student could not join class multicast group");
            None
        }
    }
}

pub fn leave(socket: &UdpSocket, group: Ipv4Addr, interface: Ipv4Addr) {
    let _ = socket.leave_multicast_v4(&group, &interface);
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Route {
    Multicast,
    Unicast,
}

#[derive(Clone, Copy, Debug)]
struct Client {
    capable: bool,
    route: Route,
    /// Received-packet count of the last report that showed progress, the
    /// multicast packets sent by then, and when.
    received: u64,
    sent_at_progress: u64,
    progress_at: Instant,
}

/// Maximum unicast fallback endpoints allowed before the Teacher link would
/// saturate, reserving 25 % headroom for control, thumbnails, and repair.
pub fn max_unicast_for_link(link_mbps: u32, stream_mbps: f32) -> usize {
    if link_mbps == 0 || stream_mbps <= 0.0 {
        return usize::MAX;
    }
    let usable = (link_mbps as f32 * 0.75) - stream_mbps;
    if usable <= 0.0 {
        return 1;
    }
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    ((usable / stream_mbps).floor() as usize).max(1)
}

/// Which Students get the multicast copy and which their own unicast copy.
#[derive(Debug, Default)]
pub struct Routes {
    enabled: bool,
    clients: HashMap<u64, Client>,
    /// Multicast packets sent in this presentation.
    sent: u64,
    /// Optional cap on unicast fallback receivers based on link speed.
    max_unicast: Option<usize>,
}

impl Routes {
    pub fn new(enabled: bool) -> Self {
        Self {
            enabled,
            ..Self::default()
        }
    }

    pub fn with_unicast_limit(mut self, max_unicast: usize) -> Self {
        self.max_unicast = Some(max_unicast.max(1));
        self
    }

    /// True when more Students are on unicast than the link-speed budget allows
    /// (signals the caller to reduce bitrate/FPS and surface a warning).
    pub fn unicast_cap_exceeded(&self) -> bool {
        let Some(limit) = self.max_unicast else {
            return false;
        };
        let (_, unicast, _) = self.counts();
        unicast > limit
    }

    /// A Student's media route is ready; multicast-capable ones start on the
    /// group and must show progress to stay there.
    pub fn ready(&mut self, id: u64, capable: bool, now: Instant) {
        let route = if self.enabled && capable {
            Route::Multicast
        } else {
            Route::Unicast
        };
        let received = self.clients.get(&id).map_or(0, |c| c.received);
        self.clients.insert(
            id,
            Client {
                capable,
                route,
                received,
                sent_at_progress: self.sent,
                progress_at: now,
            },
        );
    }

    pub fn remove(&mut self, id: u64) {
        self.clients.remove(&id);
    }

    /// Cumulative received-packet count from a receiver report.
    pub fn report(&mut self, id: u64, received_packets: u64, now: Instant) {
        if let Some(c) = self.clients.get_mut(&id) {
            if received_packets > c.received {
                c.received = received_packets;
                c.sent_at_progress = self.sent;
                c.progress_at = now;
            }
        }
    }

    pub fn sent(&mut self, packets: u64) {
        self.sent += packets;
    }

    /// Moves stalled multicast Students to unicast; returns those moved.
    pub fn evaluate(&mut self, now: Instant) -> Vec<u64> {
        let sent = self.sent;
        let mut moved = Vec::new();
        for (&id, c) in &mut self.clients {
            if c.route == Route::Multicast
                && now.duration_since(c.progress_at) >= STALL
                && sent - c.sent_at_progress >= MIN_PACKETS
            {
                c.route = Route::Unicast;
                moved.push(id);
            }
        }
        moved
    }

    pub fn route(&self, id: u64) -> Route {
        self.clients.get(&id).map_or(Route::Unicast, |c| c.route)
    }

    /// (multicast, unicast, capable) Student counts for telemetry.
    pub fn counts(&self) -> (usize, usize, usize) {
        let multicast = self
            .clients
            .values()
            .filter(|c| c.route == Route::Multicast)
            .count();
        let capable = self.clients.values().filter(|c| c.capable).count();
        (multicast, self.clients.len() - multicast, capable)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn group_follows_the_teacher_address() {
        assert_eq!(
            class_group(Ipv4Addr::new(10, 0, 55, 200)),
            Some(Ipv4Addr::new(239, 255, 55, 200))
        );
        assert_eq!(class_group(Ipv4Addr::LOCALHOST), None);
        assert_eq!(class_group(Ipv4Addr::UNSPECIFIED), None);
    }

    #[test]
    fn stalled_students_fall_back_and_working_ones_stay() {
        let start = Instant::now();
        let mut routes = Routes::new(true);
        routes.ready(1, true, start);
        routes.ready(2, true, start);
        routes.ready(3, false, start);
        assert_eq!(routes.route(1), Route::Multicast);
        assert_eq!(routes.route(3), Route::Unicast);
        // Nothing sent yet: no verdict even after a while.
        assert!(routes.evaluate(start + Duration::from_secs(10)).is_empty());
        routes.sent(50);
        routes.report(1, 40, start + Duration::from_secs(1));
        let moved = routes.evaluate(start + Duration::from_secs(4));
        assert_eq!(moved, vec![2]);
        assert_eq!(routes.route(1), Route::Multicast);
        assert_eq!(routes.route(2), Route::Unicast);
        assert_eq!(routes.counts(), (1, 2, 2));
        // Student 1 later stops receiving too.
        routes.sent(50);
        assert_eq!(routes.evaluate(start + Duration::from_secs(5)), vec![1]);
    }

    #[test]
    fn disabled_routes_are_all_unicast() {
        let mut routes = Routes::new(false);
        routes.ready(1, true, Instant::now());
        assert_eq!(routes.route(1), Route::Unicast);
    }

    #[test]
    fn unicast_fallback_cap_tracks_link_speed() {
        assert_eq!(max_unicast_for_link(100, 6.0), 11);
        assert_eq!(max_unicast_for_link(1000, 6.0), 124);
        let start = Instant::now();
        let mut routes = Routes::new(true).with_unicast_limit(1);
        routes.ready(1, false, start);
        assert!(!routes.unicast_cap_exceeded());
        routes.ready(2, false, start);
        assert!(routes.unicast_cap_exceeded());
    }

    #[test]
    fn a_joined_socket_receives_the_group_on_loopback() {
        // Multicast loopback on the same host; skipped where the OS refuses.
        let group = Ipv4Addr::new(239, 255, 77, 77);
        let receiver = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0)).unwrap();
        let port = receiver.local_addr().unwrap().port();
        if join(&receiver, u32::from(group), Ipv4Addr::UNSPECIFIED).is_none() {
            return;
        }
        receiver
            .set_read_timeout(Some(Duration::from_secs(2)))
            .unwrap();
        let sender = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0)).unwrap();
        sender.set_multicast_ttl_v4(1).unwrap();
        sender.send_to(b"rtp", (group, port)).unwrap();
        let mut buf = [0_u8; 8];
        match receiver.recv_from(&mut buf) {
            Ok((n, _)) => assert_eq!(&buf[..n], b"rtp"),
            // Hosts without a multicast route cannot loop back; not a failure here.
            Err(error) => eprintln!("multicast loopback unavailable: {error}"),
        }
    }
}
