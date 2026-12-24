# Security Policy

## Reporting a vulnerability

If you discover a security issue in Classroom (such as authentication bypass, room-key leakage, privilege escalation in `ClassroomGuardService`, or unsafe remote command execution), please report it privately to the repository maintainers rather than opening a public issue.

## Scope & threat model

- Classroom operates on trusted/semi-trusted wired school LANs.
- All control, monitoring, file transfer, remote terminal, and media channels support authenticated encryption (`security.mode = required`).
- Room pairing uses short-lived verification codes rather than embedding long-term room keys in unauthenticated HTTP downloads.
- Monitoring features that touch sensitive user activity (screen viewing, keyboard monitoring, audio listening) are opt-in and always show a visible indicator on the Student desktop.
