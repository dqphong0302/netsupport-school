import 'package:flutter/material.dart';

/// Advanced Show source target (M4).
enum ShowTargetKind {
  desktop('Toàn màn hình'),
  monitor('Chọn màn hình'),
  application('Trình chiếu ứng dụng'),
  groupLeader('Trình chiếu nhóm trưởng'),
  replay('Phát lại video / bản ghi');

  const ShowTargetKind(this.label);
  final String label;
}

/// Classroom audio state (M4), decoupled from video transport.
class ClassroomAudioState {
  const ClassroomAudioState({
    this.classMuted = false,
    this.announcing = false,
    this.showAudioEnabled = false,
    this.listeningStudentId,
  });

  final bool classMuted;
  final bool announcing;
  final bool showAudioEnabled;
  final String? listeningStudentId;

  ClassroomAudioState copyWith({
    bool? classMuted,
    bool? announcing,
    bool? showAudioEnabled,
    String? listeningStudentId,
    bool clearListening = false,
  }) =>
      ClassroomAudioState(
        classMuted: classMuted ?? this.classMuted,
        announcing: announcing ?? this.announcing,
        showAudioEnabled: showAudioEnabled ?? this.showAudioEnabled,
        listeningStudentId:
            clearListening ? null : (listeningStudentId ?? this.listeningStudentId),
      );
}

/// Audio control strip for Mute, Announce, Show Audio, and Listen to Student.
class AudioControlBar extends StatelessWidget {
  const AudioControlBar({
    super.key,
    required this.state,
    required this.onToggleMute,
    required this.onToggleAnnounce,
    required this.onToggleShowAudio,
    this.selectedStudentId,
    this.onToggleListen,
  });

  final ClassroomAudioState state;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleAnnounce;
  final VoidCallback onToggleShowAudio;
  final String? selectedStudentId;
  final ValueChanged<String?>? onToggleListen;

  @override
  Widget build(BuildContext context) {
    final listening = state.listeningStudentId != null;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilterChip(
          selected: state.classMuted,
          avatar: Icon(
            state.classMuted ? Icons.volume_off : Icons.volume_up,
            size: 16,
          ),
          label: Text(state.classMuted ? 'Đã tắt tiếng lớp' : 'Tắt tiếng lớp'),
          onSelected: (_) => onToggleMute(),
        ),
        FilterChip(
          selected: state.announcing,
          avatar: const Icon(Icons.campaign, size: 16),
          label: Text(state.announcing ? 'Đang phát loa' : 'Thông báo bằng giọng nói'),
          onSelected: (_) => onToggleAnnounce(),
        ),
        FilterChip(
          selected: state.showAudioEnabled,
          avatar: const Icon(Icons.music_note, size: 16),
          label: const Text('Âm thanh khi trình chiếu'),
          onSelected: (_) => onToggleShowAudio(),
        ),
        if (onToggleListen != null && (selectedStudentId != null || listening))
          FilterChip(
            selected: listening,
            avatar: const Icon(Icons.hearing, size: 16),
            label: Text(listening ? 'Đang nghe học viên' : 'Nghe máy học viên'),
            onSelected: (_) =>
                onToggleListen!(listening ? null : selectedStudentId),
          ),
      ],
    );
  }
}
