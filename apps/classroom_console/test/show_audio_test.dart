import 'package:classroom_console/class/show_audio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AudioControlBar toggles mute, announce, show audio, and listen',
      (tester) async {
    var state = const ClassroomAudioState();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AudioControlBar(
              state: state,
              selectedStudentId: 'pc-01',
              onToggleMute: () =>
                  setState(() => state = state.copyWith(classMuted: !state.classMuted)),
              onToggleAnnounce: () =>
                  setState(() => state = state.copyWith(announcing: !state.announcing)),
              onToggleShowAudio: () => setState(
                () => state = state.copyWith(showAudioEnabled: !state.showAudioEnabled),
              ),
              onToggleListen: (id) => setState(
                () => state = id == null
                    ? state.copyWith(clearListening: true)
                    : state.copyWith(listeningStudentId: id),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Tắt tiếng lớp'));
    await tester.pump();
    expect(state.classMuted, isTrue);

    await tester.tap(find.text('Thông báo bằng giọng nói'));
    await tester.pump();
    expect(state.announcing, isTrue);

    await tester.tap(find.text('Nghe máy học viên'));
    await tester.pump();
    expect(state.listeningStudentId, 'pc-01');
  });
}
