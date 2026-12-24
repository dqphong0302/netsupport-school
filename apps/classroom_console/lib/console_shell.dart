part of 'main.dart';

/// Values the v11 shell derives once per build of the Console.
class _ShellState {
  _ShellState({
    required this.rows,
    required this.online,
    required this.phase,
    required this.idle,
    required this.onlineSelected,
    required this.canSwitch,
    required this.sourceId,
    required this.toolsEnabled,
  });

  final List<Map<String, dynamic>> rows;
  final int online;
  final Object phase;
  final bool idle;
  final Set<String> onlineSelected;
  final bool canSwitch;
  final Object? sourceId;
  final bool toolsEnabled;

  bool get sharing => phase == 'sharing';
  bool get presenting =>
      phase == 'sharing' || phase == 'starting' || phase == 'switching';
}

/// The NetSupport School v11 Control window layout (docs/34): menu bar,
/// toolbar, group bar, mode bar, List view and status bar. All actions are
/// the Console's existing ones.
extension _ConsoleShell on _ConsoleState {
  _ShellState shellState(List<Map<String, dynamic>> rows, int online) {
    final phase = agent.state['phase'] ?? 'connecting';
    return _ShellState(
      rows: rows,
      online: online,
      phase: phase,
      idle: phase == 'idle' && agent.connected && !agent.commandBusy,
      onlineSelected: agent.students
          .where((r) => r['online'] == true && selected.contains(r['id']))
          .map((r) => r['id'] as String)
          .toSet(),
      canSwitch:
          agent.connected &&
          !agent.commandBusy &&
          (phase == 'idle' || phase == 'sharing'),
      sourceId: agent.state['source_id'],
      toolsEnabled: !agent.commandBusy && toolRecipients.isNotEmpty,
    );
  }

  Map<String, dynamic>? get singleSelectedOnline {
    final picked = agent.students
        .where((r) => r['online'] == true && selected.contains(r['id']))
        .toList();
    return picked.length == 1 ? picked.single : null;
  }

  /// v11 selection: click selects one, Ctrl/Cmd toggles, Shift extends from
  /// the last clicked Student in display order.
  void selectStudent(String id) {
    final keys = HardwareKeyboard.instance;
    rebuild(() {
      if (keys.isShiftPressed && anchorId != null) {
        final a = visibleOrder.indexOf(anchorId!);
        final b = visibleOrder.indexOf(id);
        if (a >= 0 && b >= 0) {
          selected
            ..clear()
            ..addAll(visibleOrder.sublist(a < b ? a : b, (a < b ? b : a) + 1));
          return;
        }
      }
      if (keys.isControlPressed || keys.isMetaPressed) {
        if (!selected.add(id)) selected.remove(id);
      } else {
        selected
          ..clear()
          ..add(id);
      }
      anchorId = id;
    });
  }

  void setMode(ShellMode value) {
    rebuild(() => mode = value);
    agent.savePreferences({'shell_mode': value.name});
  }

  void setIconStyle(IconStyle value) {
    rebuild(() => iconStyle = value);
    agent.savePreferences({'icon_style': value.name});
  }

  void setMonitorView(String value) {
    rebuild(() => view = value);
    agent.savePreferences({'view': value});
  }

  void setSort(StudentSort value) {
    rebuild(() => sortMode = value);
    agent.savePreferences({'sort': value.id});
  }

  void toggleOffline() {
    rebuild(() {
      showOffline = !showOffline;
      if (!showOffline) {
        final onlineIds = agent.students
            .where((r) => r['online'] == true)
            .map((r) => r['id'])
            .toSet();
        selected.removeWhere((id) => !onlineIds.contains(id));
      }
    });
    agent.savePreferences({'show_offline': showOffline});
  }

  void toggleGridAuto() {
    rebuild(() => gridAuto = !gridAuto);
    agent.savePreferences({'grid_auto': gridAuto, 'grid_size': gridSize});
  }

  void setActiveRoom(String room) {
    rebuild(() {
      activeRoom = room.trim();
      selected.clear();
    });
    agent.savePreferences({'active_room': activeRoom});
    if (agent.connected) {
      agent.request('room_set', input: {'room': activeRoom});
    }
  }

  Future<void> openKnownMachines() async {
    final result = await showKnownMachinesDialog(
      context,
      initialMachines: knownMachines,
      initialActiveRoom: activeRoom,
      liveStudents: agent.students,
      knownMacs: knownMacs,
    );
    if (result == null) return;
    rebuild(() {
      knownMachines = result.machines;
      activeRoom = result.activeRoom;
      selected.clear();
    });
    await agent.savePreferences({
      'known_machines': knownMachinesToPreferences(knownMachines),
      'active_room': activeRoom,
    });
  }

  void toggleQuickView() {
    rebuild(() => quickView = !quickView);
    agent.savePreferences({'quick_view': quickView});
  }

  void toggleMinimizeToTutorToolbar() {
    rebuild(() => minimizeToTutorToolbar = !minimizeToTutorToolbar);
    agent.savePreferences({
      'minimize_to_tutor_toolbar': minimizeToTutorToolbar,
    });
  }

  Future<void> enterTutorToolbar({bool fromMinimize = false}) async {
    if (tutorToolbarMode) return;
    restoringForTutorToolbar = true;
    rebuild(() => tutorToolbarMode = true);
    try {
      savedConsoleBounds ??= await windowManager.getBounds();
      if (fromMinimize) {
        await windowManager.restore();
      }
      await windowManager.setAlwaysOnTop(true);
      await windowManager.setMinimumSize(const Size(540, 62));
      Rect bounds = const Rect.fromLTWH(200, 32, 580, 68);
      try {
        final display = await screenRetriever.getPrimaryDisplay();
        final pos = display.visiblePosition ?? Offset.zero;
        final size = display.visibleSize ?? display.size;
        final left = pos.dx + ((size.width - 580) / 2).clamp(0.0, size.width);
        bounds = Rect.fromLTWH(left, pos.dy + 8, 580, 68);
      } catch (_) {}
      await windowManager.setBounds(bounds);
      await windowManager.show();
    } catch (_) {
      // Headless tests have no native window manager.
    } finally {
      restoringForTutorToolbar = false;
    }
  }

  Future<void> exitTutorToolbar() async {
    if (!tutorToolbarMode) return;
    rebuild(() => tutorToolbarMode = false);
    try {
      await windowManager.setAlwaysOnTop(false);
      await windowManager.setMinimumSize(const Size(740, 520));
      final target =
          savedConsoleBounds ?? const Rect.fromLTWH(100, 80, 1280, 820);
      savedConsoleBounds = null;
      await windowManager.setBounds(target);
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {
      // Headless tests have no native window manager.
    }
  }

  Future<void> openTutorNotes() async {
    if (tutorToolbarMode) await exitTutorToolbar();
    if (!mounted) return;
    final current = agent.preferences['tutor_notes'] as String? ?? '';
    final updated = await showTutorNotesDialog(context, current);
    if (updated != null) {
      await agent.savePreferences({'tutor_notes': updated});
    }
  }

  Future<void> toggleTutorBlockInternet() async {
    final ids = toolRecipients;
    if (ids.isEmpty) return;
    final anyBlocked = ids.any(restrictedStudents(agent).containsKey);
    final nextMode = anyBlocked ? 'open' : 'block_all';
    await agent.request(
      'tool_policy',
      selected: ids,
      input: {
        'class_wide': !selectionMode && currentGroup == null,
        'policy': {
          'internet': {'mode': nextMode, 'rules': <String>[]},
          'lease_minutes': 1440,
        },
      },
    );
  }

  Widget shellTutorToolbar(_ShellState s) {
    final ids = toolRecipients;
    final anyBlocked = ids.any(restrictedStudents(agent).containsKey);
    final anyLocked = lockedIds.isNotEmpty;
    final anyBlanked = blankedIds.isNotEmpty;
    return TutorToolbar(
      sharing: s.presenting,
      locked: anyLocked,
      blanked: anyBlanked,
      webBlocked: anyBlocked,
      canShow: s.presenting
          ? (agent.connected && !agent.commandBusy)
          : (s.idle && s.online > 0),
      toolsEnabled: s.toolsEnabled,
      onlineCount: s.online,
      onNotes: openTutorNotes,
      onScan: s.online > 0
          ? () async {
              await exitTutorToolbar();
              if (mounted) openScan();
            }
          : null,
      onChat: s.toolsEnabled
          ? () async {
              await exitTutorToolbar();
              if (mounted) openChat();
            }
          : null,
      onMessage: s.toolsEnabled
          ? () async {
              await exitTutorToolbar();
              if (mounted) sendClassMessage();
            }
          : null,
      onShow: () {
        if (s.presenting) {
          agent.command('stop');
        } else {
          shareClass();
        }
      },
      onLock: () => powerAction(anyLocked ? 'unlock' : 'lock'),
      onBlankAll: () => powerAction(anyBlanked ? 'unlock' : 'blank'),
      onBlockInternet: toggleTutorBlockInternet,
      onRestore: exitTutorToolbar,
    );
  }

  /// v11 Quick View bar: one button per online Student of the open group.
  /// Clicking opens that Student's View window; the presenting source is
  /// highlighted. It is a strip, so a 40-PC roster only scrolls sideways.
  Widget shellQuickView(_ShellState s) {
    final rows = [
      for (final r in s.rows)
        if (r['online'] == true) r,
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 34,
      color: const Color(0xffdfe6ef),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: rows.length,
        separatorBuilder: (_, i) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final row = rows[i];
          final id = '${row['id']}';
          final active = s.sourceId == id;
          return Tooltip(
            message: 'Mở cửa sổ View cho ${row['name']}',
            child: InkWell(
              key: ValueKey('quick-view-$id'),
              onTap: () => inspect(row),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? const Color(0xff3874c8) : Colors.white,
                  border: Border.all(color: const Color(0xffa6b0bf)),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  '${row['name']}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: active ? Colors.white : const Color(0xff1f2a37),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> quit() async {
    await agent.command('quit');
    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }

  List<ToolEntry> powerEntries(bool enabled, List<String> ops) => [
    for (final op in ops)
      op == '-'
          ? const ToolEntry.divider()
          : ToolEntry(
              switch (op) {
                'logout' => 'Đăng xuất người dùng…',
                'reboot' => 'Khởi động lại…',
                'shutdown' => 'Tắt máy…',
                'lock' => 'Khóa màn hình…',
                'blank' => 'Tắt màn hình (Blank)',
                'unlock' => 'Mở khóa màn hình',
                'clipboard_block' => 'Chặn clipboard (chế độ thi)',
                _ => 'Cho phép clipboard',
              },
              icon: switch (op) {
                'logout' => ShellAssets.menu('mi_logout'),
                'reboot' => ShellAssets.menu('mi_reboot'),
                'shutdown' => ShellAssets.menu('mi_power_off'),
                'lock' => ShellAssets.toolbar('tb_lock'),
                'blank' => ShellAssets.toolbar('tb_blank_all'),
                'unlock' => ShellAssets.toolbar('tb_unlock'),
                _ => ShellAssets.menu('mi_clipboard'),
              },
              onPressed: enabled && (op != 'unlock' || lockedIds.isNotEmpty)
                  ? () => powerAction(op)
                  : null,
            ),
  ];

  String get clipboardOp =>
      clipboardBlockedIds.isNotEmpty ? 'clipboard_allow' : 'clipboard_block';

  List<ToolEntry> showEntries(_ShellState s) => [
    ToolEntry(
      Vi.shareClass,
      icon: ShellAssets.toolbar('tb_show'),
      onPressed: s.idle && s.online > 0 ? shareClass : null,
    ),
    ToolEntry(
      s.onlineSelected.isEmpty
          ? Vi.shareSelected
          : '${Vi.shareSelected} (${s.onlineSelected.length})',
      onPressed: s.idle && s.onlineSelected.isNotEmpty
          ? () => shareSelected(s.onlineSelected.toList())
          : null,
    ),
    ToolEntry(
      Vi.presentStudent,
      onPressed:
          s.canSwitch &&
              (s.phase == 'idle' || s.sourceId != null) &&
              s.onlineSelected.length == 1 &&
              s.onlineSelected.single != s.sourceId
          ? () => presentStudent(s.onlineSelected)
          : null,
    ),
    if (s.sharing && s.sourceId != null)
      ToolEntry(
        Vi.backToTeacher,
        onPressed: s.canSwitch ? () => agent.command('switch_source') : null,
      ),
    const ToolEntry.divider(),
    ToolEntry(
      'Bảng trắng',
      icon: ShellAssets.toolbar('tb_whiteboard'),
      onPressed: agent.connected ? () => openDrawWindow('whiteboard') : null,
    ),
    ToolEntry(
      'Vẽ chú thích lên màn hình',
      icon: ShellAssets.view('view_annotate'),
      onPressed: agent.connected ? () => openDrawWindow('annotate') : null,
    ),
    const ToolEntry.divider(),
    ToolEntry(
      Vi.stopSharing,
      onPressed: agent.connected && s.presenting && !agent.commandBusy
          ? () => agent.command('stop')
          : null,
    ),
  ];

  /// Pins a dropdown into a floating, draggable panel over the main window.
  void pinToolbar(ToolButton button) {
    final entries = button.entries;
    if (entries == null || !mounted) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => PinnedToolbarPanel(
        title: button.label.replaceAll('\n', ' '),
        entries: entries,
        onClose: () {
          entry.remove();
          pinnedToolbars.remove(entry);
        },
      ),
    );
    pinnedToolbars.add(entry);
    Overlay.of(context).insert(entry);
  }

  /// Applies the saved toolbar layout: hidden buttons are dropped and, once a
  /// custom order exists, buttons follow it without the default separators.
  List<ToolButton?> toolbarLayout(List<ToolButton?> items) {
    final buttons = items.whereType<ToolButton>().toList();
    final kept = [
      for (final b in buttons)
        if (!toolbarHidden.contains(b.id)) b,
    ];
    if (toolbarOrder.isEmpty) {
      final keptIds = {for (final b in kept) b.id};
      return [
        for (final item in items)
          if (item == null) null else if (keptIds.contains(item.id)) item,
      ];
    }
    int rank(ToolButton b) {
      final at = toolbarOrder.indexOf(b.id);
      return at < 0 ? toolbarOrder.length + kept.indexOf(b) : at;
    }

    kept.sort((a, b) => rank(a).compareTo(rank(b)));
    return kept;
  }

  /// v11 "Customise toolbar": show/hide and reorder the main buttons.
  Future<void> showToolbarCustomise() async {
    final s = shellState(
      agent.students,
      agent.students.where((r) => r['online'] == true).length,
    );
    final all = shellTools(s).whereType<ToolButton>().toList();
    final order = <String>[
      ...toolbarOrder.where((id) => all.any((b) => b.id == id)),
      for (final b in all)
        if (!toolbarOrder.contains(b.id)) b.id,
    ];
    final hidden = {...toolbarHidden};
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tùy chỉnh thanh công cụ'),
          content: SizedBox(
            width: 420,
            height: 460,
            child: ListView.builder(
              itemCount: order.length,
              itemBuilder: (context, i) {
                final id = order[i];
                final button = all.firstWhere((b) => b.id == id);
                return ListTile(
                  key: ValueKey('customise-$id'),
                  dense: true,
                  leading: Checkbox(
                    value: !hidden.contains(id),
                    onChanged: (v) => setDialogState(() {
                      if (v == true) {
                        hidden.remove(id);
                      } else {
                        hidden.add(id);
                      }
                    }),
                  ),
                  title: Text(button.label.replaceAll('\n', ' ')),
                  subtitle: Text(button.tooltip),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_upward, size: 18),
                        onPressed: i == 0
                            ? null
                            : () => setDialogState(() {
                                final moved = order.removeAt(i);
                                order.insert(i - 1, moved);
                              }),
                      ),
                      IconButton(
                        icon: const Icon(Icons.arrow_downward, size: 18),
                        onPressed: i == order.length - 1
                            ? null
                            : () => setDialogState(() {
                                final moved = order.removeAt(i);
                                order.insert(i + 1, moved);
                              }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => setDialogState(() {
                hidden.clear();
                order
                  ..clear()
                  ..addAll(all.map((b) => b.id));
              }),
              child: const Text('Mặc định'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    rebuild(() {
      toolbarHidden = hidden;
      toolbarOrder = order;
    });
    agent.savePreferences({
      'toolbar_hidden': hidden.toList(),
      'toolbar_order': order,
    });
  }

  List<ToolButton?> shellTools(_ShellState s) {
    final tools = (agent.state['tools'] as Map?) ?? const {};
    final viewRow = singleSelectedOnline;
    final collectActive = agent.fileJobs.any(
      (j) =>
          j['kind'] == 'collect' &&
          (j['targets'] as List).any(
            (t) => jobTargetActive(Map<String, dynamic>.from(t as Map)),
          ),
    );
    final badgeIds = selected.isNotEmpty
        ? selected.toList()
        : agent.students.map((r) => '${r['id']}').toList();
    return [
      ToolButton(
        id: 'show',
        icon: ShellAssets.toolbar('tb_show'),
        label: s.presenting ? 'Đang\nchiếu' : 'Chiếu\nmàn hình',
        tooltip: 'Chiếu màn hình giảng viên hoặc học viên cho lớp',
        active: s.presenting,
        entries: showEntries(s),
      ),
      ToolButton(
        id: 'whiteboard',
        icon: ShellAssets.toolbar('tb_whiteboard'),
        label: 'Bảng\ntrắng',
        tooltip: 'Bảng trắng và vẽ chú thích; học viên thấy khi đang chiếu',
        entries: [
          ToolEntry(
            'Mở bảng trắng',
            onPressed: agent.connected
                ? () => openDrawWindow('whiteboard')
                : null,
          ),
          ToolEntry(
            'Vẽ chú thích lên màn hình',
            onPressed: agent.connected
                ? () => openDrawWindow('annotate')
                : null,
          ),
        ],
      ),
      ToolButton(
        id: 'view',
        icon: ShellAssets.toolbar('tb_view_client'),
        label: 'Xem\nmáy',
        tooltip:
            'Xem / điều khiển máy học viên đang chọn (nhấp đôi biểu tượng)',
        onPressed: viewRow == null ? null : () => inspect(viewRow),
      ),
      null,
      ToolButton(
        id: 'file',
        icon: ShellAssets.toolbar('tb_file_transfer'),
        label: 'Gửi\ntệp',
        tooltip: 'Gửi tệp tới học viên (hoặc kéo thả lên máy)',
        onPressed: s.toolsEnabled ? sendClassFile : null,
      ),
      ToolButton(
        id: 'collect',
        icon: ShellAssets.toolbar('tb_send_collect'),
        label: 'Thu\nbài',
        tooltip: 'Thu tệp từ máy học viên',
        active: collectActive,
        entries: [
          ToolEntry(
            'Thu tệp…',
            onPressed: s.toolsEnabled ? collectFiles : null,
          ),
          ToolEntry(
            'Tiến độ thu tệp',
            onPressed: agent.fileJobs.any((j) => j['kind'] == 'collect')
                ? () => showCollectProgress(context, agent)
                : null,
          ),
        ],
      ),
      null,
      ToolButton(
        id: 'lock',
        icon: ShellAssets.toolbar('tb_lock'),
        label: 'Khóa',
        tooltip: 'Khóa màn hình, chuột và bàn phím học viên',
        badge: lockedIds.length,
        onPressed: s.toolsEnabled ? () => powerAction('lock') : null,
      ),
      ToolButton(
        id: 'unlock',
        icon: ShellAssets.toolbar('tb_unlock'),
        label: 'Mở\nkhóa',
        tooltip: 'Mở khóa màn hình học viên',
        onPressed: s.toolsEnabled && lockedIds.isNotEmpty
            ? () => powerAction('unlock')
            : null,
      ),
      ToolButton(
        id: 'blank',
        icon: ShellAssets.toolbar('tb_blank_all'),
        label: 'Tắt\nmàn hình',
        tooltip: 'Tắt màn hình học viên (đen hoàn toàn); Mở khóa để bật lại',
        badge: blankedIds.length,
        onPressed: s.toolsEnabled ? () => powerAction('blank') : null,
      ),
      null,
      ToolButton(
        id: 'web',
        icon: ShellAssets.toolbar('tb_web_access'),
        label: 'Truy cập\nweb',
        tooltip: 'Giới hạn Internet, website AI, mở website',
        badge: restrictedStudents(agent).length,
        entries: [
          ToolEntry(
            'Giới hạn Internet…',
            icon: ShellAssets.toolbar('tb_web_access'),
            onPressed: s.toolsEnabled ? internetAccess : null,
          ),
          ToolEntry(
            'Website AI…',
            checked: AiSitesState.of(tools).blocking,
            onPressed: s.toolsEnabled
                ? () => showAiSites(context, agent)
                : null,
          ),
          ToolEntry(
            'Ảnh minh chứng (${evidenceItems(tools).length})',
            onPressed: evidenceItems(tools).isEmpty
                ? null
                : () => showEvidence(context, agent),
          ),
          const ToolEntry.divider(),
          ToolEntry(
            'Mở website…',
            icon: ShellAssets.menu('mi_website'),
            onPressed: s.toolsEnabled ? openWebsite : null,
          ),
        ],
      ),
      ToolButton(
        id: 'apps',
        icon: ShellAssets.toolbar('tb_app_access'),
        label: 'Ứng\ndụng',
        tooltip: 'Kiểm soát ứng dụng và VS Code',
        badge:
            appsBlockedStudents(agent).length +
            vscodeBlockedStudents(agent).length,
        entries: [
          ToolEntry(
            'Chặn ứng dụng…',
            onPressed: s.toolsEnabled ? appControl : null,
          ),
          ToolEntry(
            'Tiện ích VS Code…',
            onPressed: s.toolsEnabled ? vscodeAccess : null,
          ),
        ],
      ),
      ToolButton(
        id: 'manage',
        icon: ShellAssets.toolbar('tb_manage'),
        label: 'Quản lý\nmáy',
        tooltip: 'Đăng xuất, khởi động lại, tắt máy, clipboard, phần cứng',
        entries: [
          ToolEntry(
            'Bật máy (Wake-on-LAN)',
            icon: ShellAssets.menu('mi_power_on'),
            onPressed: agent.connected ? wakeStudents : null,
          ),
          const ToolEntry.divider(),
          ...powerEntries(s.toolsEnabled, [
            'logout',
            'reboot',
            'shutdown',
            '-',
            clipboardOp,
          ]),
          const ToolEntry.divider(),
          ToolEntry(
            'Phần cứng (USB, Wi-Fi…)…',
            onPressed: agent.connected && !agent.commandBusy
                ? () {
                    agent.pendingObserveFocus = 'hardware';
                    setMode(ShellMode.device);
                  }
                : null,
          ),
        ],
      ),
      null,
      ToolButton(
        id: 'communicate',
        icon: ShellAssets.toolbar('tb_communicate'),
        label: 'Liên\nlạc',
        tooltip: 'Gửi tin nhắn và xem phản hồi của học viên',
        badge: toolActivity.unread,
        entries: [
          ToolEntry(
            'Gửi tin nhắn…',
            icon: ShellAssets.menu('mi_message'),
            onPressed: s.toolsEnabled ? sendClassMessage : null,
          ),
          ToolEntry(
            'Tin nhắn mẫu',
            children: [
              for (final preset in presetMessages(agent))
                ToolEntry(
                  preset,
                  onPressed: s.toolsEnabled ? () => sendPreset(preset) : null,
                ),
              const ToolEntry.divider(),
              ToolEntry(
                'Quản lý tin nhắn mẫu…',
                onPressed: () => managePresetMessages(context, agent),
              ),
            ],
          ),
          ToolEntry(
            'Chat…',
            icon: ShellAssets.menu('mi_chat'),
            onPressed: agent.connected ? openChat : null,
          ),
          ToolEntry(
            toolActivity.unread == 0
                ? 'Phản hồi của học viên'
                : 'Phản hồi của học viên (${toolActivity.unread} mới)',
            icon: ShellAssets.menu('mi_chat'),
            onPressed: () => showRepliesDialog(context, toolActivity),
          ),
        ],
      ),
      ToolButton(
        id: 'help',
        icon: ShellAssets.toolbar('tb_help_requests'),
        label: 'Giơ\ntay',
        tooltip: 'Học viên đang yêu cầu trợ giúp',
        badge: helpRequests(agent).length,
        onPressed: agent.connected
            ? () => showHelpRequests(context, agent, onView: inspect)
            : null,
      ),
      ToolButton(
        id: 'register',
        icon: ShellAssets.toolbar('tb_student_register'),
        label: 'Điểm\ndanh',
        tooltip: 'Yêu cầu học viên nhập họ tên, xem danh sách điểm danh',
        entries: [
          ToolEntry(
            'Yêu cầu học viên điểm danh',
            onPressed: s.toolsEnabled
                ? () => takeRegister(context, agent, toolRecipients)
                : null,
          ),
          ToolEntry(
            'Danh sách điểm danh…',
            onPressed: () => showRegister(context, agent),
          ),
        ],
      ),
      ToolButton(
        id: 'lesson',
        icon: ShellAssets.toolbar('tb_journal'),
        label: 'Bài\nhọc',
        tooltip: 'Thông tin bài học hiện trên thanh công cụ của học viên',
        active: currentLesson(agent) != null,
        onPressed: agent.connected
            ? () => showLessonDialog(context, agent)
            : null,
      ),
      ToolButton(
        id: 'random',
        icon: ShellAssets.toolbar('tb_random_student'),
        label: 'Chọn\nngẫu nhiên',
        tooltip: 'Chọn ngẫu nhiên một học viên đang online',
        onPressed: s.online > 0 ? pickRandomStudent : null,
      ),
      ToolButton(
        id: 'reward',
        icon: 'assets/brand/sizes/32/reward_star.png',
        label: 'Thưởng',
        tooltip: 'Thưởng sao cho máy đang chọn',
        entries: [
          ToolEntry(
            'Thưởng 1 sao',
            onPressed: selected.isEmpty ? null : () => reward({'delta': 1}),
          ),
          ToolEntry(
            'Bớt 1 sao',
            onPressed: selected.isEmpty ? null : () => reward({'delta': -1}),
          ),
          ToolEntry(
            'Xoá sao của máy đã chọn',
            onPressed: selected.isEmpty ? null : () => reward({'clear': true}),
          ),
        ],
      ),
      ToolButton(
        id: 'scan',
        icon: ShellAssets.toolbar('tb_scan'),
        label: 'Quét\nmàn hình',
        tooltip: 'Xem lần lượt màn hình các máy (Scan)',
        onPressed: s.online > 0 ? openScan : null,
      ),
      ToolButton(
        id: 'monitor',
        icon: ShellAssets.toolbar('tb_recording'),
        label: 'Giám\nsát',
        tooltip: 'Theo dõi hoạt động, ghi màn hình, huy hiệu giám sát',
        active: activityMonitoringOn,
        badge: toolActivity.unreadDisconnects,
        entries: [
          ToolEntry(
            'Theo dõi hoạt động',
            checked: activityMonitoringOn,
            onPressed: agent.commandBusy ? null : toggleActivityMonitoring,
          ),
          ToolEntry(
            'Ghi màn hình…',
            onPressed: agent.connected
                ? () => showRecordings(context, agent, const [])
                : null,
          ),
          ToolEntry(
            'Huy hiệu giám sát…',
            onPressed:
                agent.connected &&
                    !agent.commandBusy &&
                    agent.students.isNotEmpty
                ? () => showMonitoringBadge(context, agent, badgeIds)
                : null,
          ),
          const ToolEntry.divider(),
          ToolEntry(
            toolActivity.disconnects.isEmpty
                ? 'Cảnh báo mất kết nối'
                : 'Cảnh báo mất kết nối (${toolActivity.disconnects.length})',
            onPressed: () => showDisconnectsDialog(context, toolActivity),
          ),
        ],
      ),
      ToolButton(
        id: 'launch',
        icon: ShellAssets.toolbar('tb_quick_launch'),
        label: 'Chạy\nứng dụng',
        tooltip: 'Khởi chạy ứng dụng trên máy học viên',
        onPressed: s.toolsEnabled ? launchApps : null,
      ),
      null,
      ToolButton(
        id: 'settings',
        icon: ShellAssets.toolbar('tb_settings'),
        label: 'Cài đặt',
        tooltip: 'Cài đặt lớp học',
        onPressed: s.idle ? settings : null,
      ),
    ];
  }

  List<ShellMenu> shellMenus(_ShellState s) {
    final viewRow = singleSelectedOnline;
    final onlineRows = s.rows.where((r) => r['online'] == true).toList();
    return [
      ShellMenu('Lớp học', [
        ToolEntry(
          currentLesson(agent) == null ? 'Bắt đầu bài học…' : 'Sửa bài học…',
          icon: ShellAssets.toolbar('tb_journal'),
          onPressed: agent.connected
              ? () => showLessonDialog(context, agent)
              : null,
        ),
        ToolEntry(
          'Trình hướng dẫn buổi học…',
          onPressed: agent.connected
              ? () => showDialog<void>(
                    context: context,
                    builder: (_) => ClassWizardDialog(
                      onStart: (plan) => agent.request(
                        'lesson_set',
                        input: {
                          'lesson': {
                            'title': plan.title,
                            'teacher': plan.teacherName,
                            'objectives': plan.steps.map((e) => e.title).join(', '),
                          },
                        },
                      ),
                    ),
                  )
              : null,
        ),
        ToolEntry(
          'Quản lý phòng máy (200 máy)…',
          onPressed: () => showRoomManagementDialog(context, agent.students),
        ),
        ToolEntry(
          'Kết thúc bài học',
          onPressed: currentLesson(agent) == null
              ? null
              : () => agent.request('lesson_set', input: {'lesson': null}),
        ),
        const ToolEntry.divider(),
        ...showEntries(s),
        const ToolEntry.divider(),
        ToolEntry(
          Vi.rescan,
          onPressed: agent.connected && !agent.commandBusy
              ? agent.rescan
              : null,
        ),
        ToolEntry(
          activeRoom.isEmpty
              ? 'Chế độ phòng (Tất cả)'
              : 'Chế độ phòng ($activeRoom)',
          children: [
            ToolEntry(
              'Tất cả phòng',
              checked: activeRoom.isEmpty,
              onPressed: () => setActiveRoom(''),
            ),
            for (final r in roomNamesOf(knownMachines))
              ToolEntry(
                'Phòng $r',
                checked: activeRoom == r,
                onPressed: () => setActiveRoom(r),
              ),
            const ToolEntry.divider(),
            ToolEntry(
              'Quản lý danh sách máy đã biết…',
              onPressed: openKnownMachines,
            ),
          ],
        ),
        ToolEntry(
          'Cài đặt lớp học…',
          icon: ShellAssets.toolbar('tb_settings'),
          onPressed: s.idle ? settings : null,
        ),
        if (Platform.isMacOS)
          ToolEntry(
            'Quyền macOS…',
            onPressed: () => showMacPermissions(context, agent),
          ),
        ToolEntry(
          selected.isEmpty
              ? 'Thu thập chẩn đoán cả lớp…'
              : 'Thu thập chẩn đoán máy đã chọn…',
          onPressed: agent.connected
              ? () => collectDiagnostics(context, agent, selected.toList())
              : null,
        ),
        const ToolEntry.divider(),
        ToolEntry('Thoát Classroom', onPressed: quit),
      ]),
      ShellMenu('Học viên', [
        ToolEntry(
          'Xem màn hình',
          icon: ShellAssets.toolbar('tb_view_client'),
          onPressed: viewRow == null ? null : () => inspect(viewRow),
        ),
        ToolEntry(
          'Chụp màn hình',
          icon: ShellAssets.menu('mi_screenshot'),
          onPressed: viewRow == null ? null : () => screenshotStudent(viewRow),
        ),
        const ToolEntry.divider(),
        ToolEntry(
          Vi.selectAllOnline,
          onPressed: onlineRows.isEmpty
              ? null
              : () => rebuild(
                  () =>
                      selected.addAll(onlineRows.map((r) => r['id'] as String)),
                ),
        ),
        ToolEntry(
          Vi.clearSelection,
          onPressed: selected.isEmpty ? null : () => rebuild(selected.clear),
        ),
        const ToolEntry.divider(),
        ToolEntry(
          'Gửi tin nhắn…',
          icon: ShellAssets.menu('mi_message'),
          onPressed: s.toolsEnabled ? sendClassMessage : null,
        ),
        ToolEntry(
          'Gửi tệp…',
          icon: ShellAssets.toolbar('tb_file_transfer'),
          onPressed: s.toolsEnabled ? sendClassFile : null,
        ),
        ToolEntry('Thu tệp…', onPressed: s.toolsEnabled ? collectFiles : null),
        const ToolEntry.divider(),
        ...powerEntries(s.toolsEnabled, ['lock', 'unlock']),
        ToolEntry(
          'Quản lý nguồn',
          children: [
            ToolEntry(
              'Bật máy (Wake-on-LAN)',
              icon: ShellAssets.menu('mi_power_on'),
              onPressed: agent.connected ? wakeStudents : null,
            ),
            ...powerEntries(s.toolsEnabled, ['logout', 'reboot', 'shutdown']),
          ],
        ),
        const ToolEntry.divider(),
        ToolEntry(
          'Chạy ứng dụng…',
          icon: ShellAssets.menu('mi_launch'),
          onPressed: s.toolsEnabled ? launchApps : null,
        ),
        ToolEntry(
          'Mở website…',
          icon: ShellAssets.menu('mi_website'),
          onPressed: s.toolsEnabled ? openWebsite : null,
        ),
      ]),
      ShellMenu('Nhóm', groupMenu()),
      ShellMenu('Bố cục', [
        ToolEntry(
          'Hiện sơ đồ phòng',
          checked: mode == ShellMode.normal && iconStyle == IconStyle.layout,
          onPressed: () {
            setMode(ShellMode.normal);
            setIconStyle(IconStyle.layout);
          },
        ),
        ToolEntry(
          'Khóa bố cục',
          checked: layoutLocked,
          onPressed: () {
            rebuild(() => layoutLocked = !layoutLocked);
            agent.savePreferences({'layout_locked': layoutLocked});
          },
        ),
        ToolEntry(
          'Ảnh nền',
          children: [
            for (final (path, label) in const [
              (null, 'Không có'),
              ('assets/layout/layout_bg_classroom.png', 'Phòng học'),
              ('assets/layout/layout_bg_lab.png', 'Phòng máy'),
            ])
              ToolEntry(
                label,
                checked: layoutBackground == path,
                onPressed: () {
                  rebuild(() => layoutBackground = path);
                  agent.savePreferences({'layout_background': path});
                },
              ),
          ],
        ),
        ToolEntry(
          'Xếp lại tự động',
          onPressed: layoutPositions.isEmpty || layoutLocked
              ? null
              : () {
                  rebuild(layoutPositions.clear);
                  agent.savePreferences({'layout_positions': {}});
                },
        ),
      ]),
      ShellMenu('Xem', [
        for (final m in ShellMode.values)
          ToolEntry(m.label, checked: m == mode, onPressed: () => setMode(m)),
        const ToolEntry.divider(),
        ToolEntry(
          'Kiểu biểu tượng',
          children: [
            for (final st in IconStyle.values)
              ToolEntry(
                st.label,
                checked: st == iconStyle,
                onPressed: () => setIconStyle(st),
              ),
          ],
        ),
        ToolEntry(
          'Kiểu giám sát',
          children: [
            for (final (id, label) in const [
              ('grid', 'Lưới thumbnail'),
              ('list', 'Danh sách'),
              ('compact', 'Danh sách gọn'),
            ])
              ToolEntry(
                label,
                checked: view == id,
                onPressed: () => setMonitorView(id),
              ),
          ],
        ),
        ToolEntry(
          'Sắp xếp',
          children: [
            for (final m in StudentSort.values)
              ToolEntry(
                m.label,
                checked: m == sortMode,
                onPressed: () => setSort(m),
              ),
          ],
        ),
        const ToolEntry.divider(),
        ToolEntry(
          'Hiện máy offline',
          checked: showOffline,
          onPressed: toggleOffline,
        ),
        ToolEntry(
          'Tự vừa cỡ thumbnail',
          checked: gridAuto,
          onPressed: toggleGridAuto,
        ),
        ToolEntry(
          'Thanh xem nhanh',
          checked: quickView,
          onPressed: toggleQuickView,
        ),
        ToolEntry(
          'Thu nhỏ thành Tutor Toolbar',
          icon: ShellAssets.tutorToolbar('tt_restore'),
          onPressed: enterTutorToolbar,
        ),
        ToolEntry(
          'Tự hiện Tutor Toolbar khi thu nhỏ',
          checked: minimizeToTutorToolbar,
          onPressed: toggleMinimizeToTutorToolbar,
        ),
        const ToolEntry.divider(),
        ToolEntry(
          'Tùy chỉnh thanh công cụ…',
          onPressed: showToolbarCustomise,
        ),
      ]),
      ShellMenu('Trợ giúp', [
        ToolEntry(
          'Giới thiệu Classroom',
          icon: ShellAssets.menu('mi_help'),
          onPressed: () => showAboutDialog(
            context: context,
            applicationName: 'Classroom',
            applicationIcon: const AssetIcon(
              'assets/brand/logo_mark.png',
              size: 48,
            ),
          ),
        ),
      ]),
    ];
  }

  StudentLook studentLook(Map<String, dynamic> r) {
    final id = '${r['id']}';
    final tools = (agent.state['tools'] as Map?) ?? const {};
    final online = r['online'] == true;
    final live = liveOf(r);
    return StudentLook(
      label: registeredNames(agent)[id] ?? primaryLabel(r),
      avatar: online ? 'student_online' : 'student_offline',
      badges: [
        if (helpRequests(agent).any((h) => h.$1 == id)) 'badge_help',
        if ((rewardStars(agent)[id] ?? 0) > 0) 'badge_reward',
        if (blankedIds.contains(id))
          'badge_blank'
        else if (lockedIds.contains(id))
          'badge_locked',
        if (agent.state['source_id'] == id) 'badge_showing',
        if (studentIsRecording(tools, id)) 'badge_recording',
        if (restrictedStudents(agent).containsKey(id)) 'badge_web_blocked',
        if (appsBlockedStudents(agent).contains(id)) 'badge_app_blocked',
      ],
      details: [
        registeredNames(agent)[id] ?? '',
        '${rewardStars(agent)[id] ?? ''}',
        '${r['ip']}',
        online ? 'Online' : 'Offline',
        liveText(live),
      ],
    );
  }

  /// One-line summary of what a Student is doing (Details style).
  String liveText(Map? live) {
    if (live == null) return '';
    final url = live['url'];
    if (url is String && url.isNotEmpty) return '${live['tab_title'] ?? url}';
    final apps = live['apps'];
    if (apps is List && apps.isNotEmpty && apps.first is Map) {
      return lookAppUp('${(apps.first as Map)['app']}').name;
    }
    return '';
  }

  Widget shellBody(_ShellState s) {
    visibleOrder = [for (final r in s.rows) '${r['id']}'];
    Widget content;
    if (s.rows.isEmpty) {
      content = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/empty/empty_no_students.png', width: 240),
            const SizedBox(height: 12),
            Text(
              agent.connected
                  ? (query.isEmpty ? Vi.noStudents : Vi.noMatch)
                  : Vi.connecting,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            const Text(Vi.waiting),
          ],
        ),
      );
    } else if (mode == ShellMode.web) {
      final ids = toolRecipients;
      content = ids.isEmpty
          ? const Center(child: Text('Không có học viên online'))
          : InternetWindow(
              agent: agent,
              studentIds: ids,
              audience: audienceText,
              classWide: !selectionMode,
            );
    } else if (mode == ShellMode.application) {
      final ids = toolRecipients;
      content = ids.isEmpty
          ? const Center(child: Text('Không có học viên online'))
          : AppsWindow(
              agent: agent,
              studentIds: ids,
              audience: audienceText,
              classWide: !selectionMode,
            );
    } else if (mode == ShellMode.device) {
      content = HardwareControlWindow(agent: agent);
    } else if (mode == ShellMode.print) {
      content = PrintModePane(
        agent: agent,
        studentIds: toolRecipients,
        audience: audienceText,
      );
    } else if (mode == ShellMode.audio) {
      content = AudioModePane(
        agent: agent,
        studentIds: toolRecipients,
        audience: audienceText,
      );
    } else if (mode == ShellMode.survey) {
      content = SurveyModePane(
        agent: agent,
        studentIds: toolRecipients,
        audience: audienceText,
      );
    } else if (mode == ShellMode.qa) {
      content = QaExamModePane(
        agent: agent,
        studentIds: toolRecipients,
        audience: audienceText,
      );
    } else if (mode == ShellMode.tech) {
      content = TechConsoleModePane(
        agent: agent,
        rows: s.rows,
      );
    } else if (mode == ShellMode.normal) {
      final icons = StudentIconView(
        rows: s.rows,
        style: iconStyle,
        selected: selected,
        look: studentLook,
        onSelect: selectStudent,
        onOpen: (r) {
          if (r['online'] == true) inspect(r);
        },
        onMenu: collectMenu,
        onClear: () => rebuild(selected.clear),
        thumbnail: (r) => agent.images[r['id']] == null ? null : image(r),
        detailHeaders: const [
          'Tên đăng ký',
          'Sao',
          'Địa chỉ IP',
          'Trạng thái',
          'Đang dùng',
        ],
      );
      content = iconStyle != IconStyle.layout
          ? icons
          : ClassroomLayoutView(
              rows: s.rows,
              icons: icons,
              positions: layoutPositions,
              locked: layoutLocked,
              background: layoutBackground,
              onClear: () => rebuild(selected.clear),
              onMoved: (id, at) {
                rebuild(() => layoutPositions[id] = at);
                agent.savePreferences({
                  'layout_positions': {
                    for (final e in layoutPositions.entries)
                      e.key: [e.value.dx, e.value.dy],
                  },
                });
              },
            );
    } else {
      content = Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: LayoutBuilder(
          builder: (context, c) => view == 'grid'
              ? GridView.builder(
                  gridDelegate: gridLayout(c, s.rows.length),
                  itemCount: s.rows.length,
                  itemBuilder: (context, i) => ThumbnailOnScreen(
                    key: ValueKey('shown-${s.rows[i]['id']}'),
                    agent: agent,
                    id: '${s.rows[i]['id']}',
                    child: fileDrop(s.rows[i], card(s.rows[i])),
                  ),
                )
              : ListView.separated(
                  itemCount: s.rows.length,
                  separatorBuilder: (_, i) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => ThumbnailOnScreen(
                    key: ValueKey('shown-${s.rows[i]['id']}'),
                    agent: agent,
                    id: '${s.rows[i]['id']}',
                    child: fileDrop(
                      s.rows[i],
                      view == 'compact'
                          ? compact(s.rows[i])
                          : card(s.rows[i], list: true),
                    ),
                  ),
                ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShellModeBar(mode: mode, onSelect: setMode),
        Expanded(
          child: ColoredBox(
            color: mode == ShellMode.normal
                ? Colors.white
                : const Color(0xfff3f5f9),
            child: content,
          ),
        ),
      ],
    );
  }

  Widget shellSearch() => SizedBox(
    width: 190,
    height: 23,
    child: TextField(
      onChanged: (v) => rebuild(() => query = v),
      style: const TextStyle(fontSize: 11.5),
      decoration: const InputDecoration(
        hintText: Vi.search,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        prefixIcon: Icon(Icons.search, size: 15),
        prefixIconConstraints: BoxConstraints(minWidth: 26),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderSide: BorderSide.none),
      ),
    ),
  );

  /// Status-bar reminder that the room key is in use, with its short
  /// fingerprint so a Teacher and a Student can be compared by eye.
  String get securityLabel {
    final security = agent.state['security'];
    if (security is! Map) return '';
    final mode = '${security['mode'] ?? 'off'}';
    if (mode == 'off') return '';
    final fingerprint = '${security['fingerprint'] ?? ''}';
    return fingerprint.isEmpty
        ? 'Mã hoá: $mode'
        : 'Mã hoá: $mode · $fingerprint';
  }

  Widget shellStatus(_ShellState s, String? sourceName) {
    final status = !agent.connected
        ? 'Mất kết nối với dịch vụ nền'
        : agent.commandBusy
        ? 'Đang xử lý…'
        : switch (s.phase) {
            'sharing' => '${Vi.presenting}: ${sourceName ?? 'Giảng viên'}',
            'switching' => 'Đang đổi nguồn chiếu…',
            'starting' => 'Đang bắt đầu…',
            'stopping' => 'Đang kết thúc phiên chiếu…',
            'idle' => 'Sẵn sàng',
            _ => 'Đang kết nối…',
          };
    return ShellStatusBar(
      segments: [
        Text(
          [status, ?agent.notice].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(agent.connected ? 'Giảng viên ${agent.state['teacher_ip']}' : '—'),
        Text('${s.online}/${agent.students.length} học viên kết nối'),
        Text(
          selected.isEmpty
              ? '${currentGroup?.name ?? 'Tất cả'} : ${s.rows.length}'
              : 'Đã chọn : ${selected.length}',
        ),
        if (activeRoom.isNotEmpty) Text('Phòng : $activeRoom'),
        if (securityLabel.isNotEmpty) Text(securityLabel),
      ],
      trailing: [
        if (mode == ShellMode.monitor && view == 'grid')
          SizedBox(
            width: 120,
            height: 22,
            child: Slider(
              value: gridSize,
              min: 180,
              max: 480,
              divisions: 15,
              label: '${gridSize.round()} px',
              semanticFormatterCallback: (v) =>
                  'Kích thước ô ${v.round()} pixel',
              onChanged: (value) => rebuild(() {
                gridSize = value;
                gridAuto = false;
              }),
              onChangeEnd: (_) => agent.savePreferences({
                'grid_auto': gridAuto,
                'grid_size': gridSize,
              }),
            ),
          ),
        if (mode == ShellMode.monitor) ...[
          IconButton(
            key: const ValueKey('grid-auto-toggle'),
            tooltip: 'Tự động sắp xếp kích thước ô máy',
            icon: const Icon(Icons.auto_awesome_mosaic_outlined, size: 16),
            isSelected: gridAuto,
            visualDensity: VisualDensity.compact,
            onPressed: toggleGridAuto,
          ),
          ToggleButtons(
            constraints: const BoxConstraints(minWidth: 26, minHeight: 20),
            isSelected: [
              for (final v in const ['grid', 'list', 'compact']) v == view,
            ],
            onPressed: (i) =>
                setMonitorView(const ['grid', 'list', 'compact'][i]),
            children: const [
              Tooltip(
                message: 'Dạng lưới',
                child: Icon(Icons.grid_view, size: 14),
              ),
              Tooltip(
                message: 'Dạng danh sách',
                child: Icon(Icons.view_list_outlined, size: 15),
              ),
              Tooltip(
                message: 'Danh sách gọn',
                child: Icon(Icons.format_list_bulleted, size: 15),
              ),
            ],
          ),
        ],
        IconButton(
          key: const ValueKey('offline-visibility-toggle'),
          tooltip: showOffline ? 'Ẩn máy offline' : 'Hiện máy offline',
          icon: Icon(
            showOffline
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 16,
          ),
          isSelected: !showOffline,
          visualDensity: VisualDensity.compact,
          onPressed: toggleOffline,
        ),
        const SizedBox(width: 8),
        ListenableBuilder(
          listenable: agent,
          builder: (_, _) => PerformanceToggle(agent: agent),
        ),
      ],
    );
  }

  Set<String> get blankedIds => {
    for (final id
        in ((agent.state['tools'] as Map? ?? const {})['blanked'] as List? ??
            const []))
      '$id',
  };

  /// Who a command goes to, in words, for dialog subtitles.
  String get audienceText {
    final n = toolRecipients.length;
    if (selected.isNotEmpty) return '$n máy đã chọn';
    final g = currentGroup;
    return g == null
        ? 'cả lớp ($n máy online)'
        : 'nhóm ${g.name} ($n máy online)';
  }

  void openChat() => showChat(
    context,
    agent,
    recipients: () => toolRecipients,
    audience: audienceText,
  );

  void openScan() => showScan(
    context,
    agent,
    ids: [
      for (final r in agent.students)
        if (r['online'] == true && inRoom(r) && inGroup(r)) '${r['id']}',
    ],
    title: 'Scan ${currentGroup?.name ?? 'cả lớp'}',
    onView: inspect,
  );

  Widget shellGroupBar() => ShellGroupBar(
    groups: [
      ShellGroup('all', 'Tất cả', agent.students.where(inRoom).length),
      for (final g in groups)
        ShellGroup(
          g.id,
          g.name,
          agent.students
              .where((r) => inRoom(r) && g.members.contains(r['id']))
              .length,
        ),
    ],
    current: currentGroup == null ? 'all' : group,
    onSelect: (id) => rebuild(() {
      group = id;
      selected.clear();
    }),
    onContextMenu: showGroupContextMenu,
    trailing: shellSearch(),
  );

  Future<void> showGroupContextMenu(String groupId, Offset at) async {
    final target = groups.where((g) => g.id == groupId).firstOrNull;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy, at.dx, at.dy),
      items: [
        PopupMenuItem(
          value: 'create',
          enabled: selected.isNotEmpty,
          child: const Text('Tạo nhóm từ máy đã chọn…'),
        ),
        if (target != null) ...[
          PopupMenuItem(
            value: 'add',
            enabled: selected.isNotEmpty,
            child: Text('Thêm máy đã chọn vào "${target.name}"'),
          ),
          PopupMenuItem(
            value: 'remove',
            enabled: selected.any(target.members.contains),
            child: Text('Bớt máy đã chọn khỏi "${target.name}"'),
          ),
          const PopupMenuDivider(),
          const PopupMenuItem(value: 'rename', child: Text('Đổi tên nhóm…')),
          const PopupMenuItem(value: 'delete', child: Text('Xóa nhóm')),
        ],
      ],
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'create':
        final members = {...selected};
        final name = await askGroupName(context, 'Tạo nhóm mới');
        if (name == null) return;
        final created = StudentGroup(newGroupId(groups), name, members);
        rebuild(() {
          groups = [...groups, created];
          group = created.id;
          selected.clear();
        });
        saveGroups();
      case 'add':
        if (target == null) return;
        final added = {...selected};
        rebuild(selected.clear);
        updateGroup(
          target.id,
          (x) => x.copyWith(members: {...x.members, ...added}),
        );
      case 'remove':
        if (target == null) return;
        final removed = {...selected};
        rebuild(selected.clear);
        updateGroup(
          target.id,
          (x) => x.copyWith(members: x.members.difference(removed)),
        );
      case 'rename':
        if (target == null) return;
        final name = await askGroupName(context, 'Đổi tên nhóm', target.name);
        if (name != null) updateGroup(target.id, (x) => x.copyWith(name: name));
      case 'delete':
        if (target == null) return;
        rebuild(() {
          groups = [
            for (final x in groups)
              if (x.id != target.id) x,
          ];
          if (group == target.id) group = 'all';
          selected.clear();
        });
        saveGroups();
    }
  }

  void saveGroups() =>
      agent.savePreferences({'groups': groupsToPreferences(groups)});

  void updateGroup(String id, StudentGroup Function(StudentGroup) change) {
    rebuild(
      () => groups = [for (final x in groups) x.id == id ? change(x) : x],
    );
    saveGroups();
  }

  List<ToolEntry> groupMenu() {
    final g = currentGroup;
    return [
      ToolEntry(
        'Tạo nhóm từ máy đã chọn…',
        onPressed: selected.isEmpty
            ? null
            : () async {
                final members = {...selected};
                final name = await askGroupName(context, 'Tạo nhóm mới');
                if (name == null) return;
                final created = StudentGroup(newGroupId(groups), name, members);
                rebuild(() {
                  groups = [...groups, created];
                  group = created.id;
                  selected.clear();
                });
                saveGroups();
              },
      ),
      ToolEntry(
        'Thêm máy đã chọn vào nhóm',
        children: [
          for (final other in groups)
            ToolEntry(
              other.name,
              onPressed: selected.isEmpty
                  ? null
                  : () => updateGroup(
                      other.id,
                      (x) => x.copyWith(members: {...x.members, ...selected}),
                    ),
            ),
        ],
      ),
      ToolEntry(
        'Bớt máy đã chọn khỏi nhóm này',
        onPressed: g == null || selected.isEmpty
            ? null
            : () {
                final removed = {...selected};
                rebuild(selected.clear);
                updateGroup(
                  g.id,
                  (x) => x.copyWith(members: x.members.difference(removed)),
                );
              },
      ),
      const ToolEntry.divider(),
      ToolEntry(
        'Đổi tên nhóm…',
        onPressed: g == null
            ? null
            : () async {
                final name = await askGroupName(
                  context,
                  'Đổi tên nhóm',
                  g.name,
                );
                if (name != null) {
                  updateGroup(g.id, (x) => x.copyWith(name: name));
                }
              },
      ),
      ToolEntry(
        'Xoá nhóm',
        onPressed: g == null
            ? null
            : () {
                rebuild(() {
                  groups = [
                    for (final x in groups)
                      if (x.id != g.id) x,
                  ];
                  group = 'all';
                });
                saveGroups();
              },
      ),
      const ToolEntry.divider(),
      ToolEntry(
        g == null ? 'Scan cả lớp…' : 'Scan nhóm ${g.name}…',
        icon: ShellAssets.toolbar('tb_scan'),
        onPressed: agent.students.any((r) => r['online'] == true)
            ? openScan
            : null,
      ),
    ];
  }

  /// v11 Power On [M58]: wakes the offline Students that are selected (or
  /// in the open group) using the MAC addresses they reported earlier.
  Future<void> wakeStudents() async {
    final offline = [
      for (final r in agent.students)
        if (r['online'] != true &&
            (selected.isEmpty ? inGroup(r) : selected.contains(r['id'])))
          '${r['id']}',
    ];
    final macs = knownMacs;
    final known = [
      for (final id in offline)
        if (macs[id] != null) macs[id]!,
    ];
    final messenger = ScaffoldMessenger.of(context);
    if (offline.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Không có máy offline nào để bật')),
      );
      return;
    }
    if (known.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Chưa biết địa chỉ MAC: máy cần kết nối với bản Student mới ít nhất một lần',
          ),
        ),
      );
      return;
    }
    final result = await agent.request('wake', input: {'macs': known});
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result['ok'] == true
              ? 'Đã gửi lệnh bật máy tới ${known.length} máy'
                    '${known.length < offline.length ? ' (${offline.length - known.length} máy chưa biết MAC)' : ''}'
              : agent.error ?? Agent.failure(result),
        ),
      ),
    );
  }

  Future<void> reward(Map<String, dynamic> input) =>
      agent.request('reward', selected: selected.toList(), input: input);

  Future<void> sendPreset(String text) async {
    final ids = toolRecipients;
    if (ids.isEmpty) return;
    await agent.command('tool_message', ids, {
      'text': text,
      'allow_reply': true,
    });
  }

  /// v11 Random Student [M43]: picks one online Student of the open group,
  /// selects it and names it.
  Future<void> pickRandomStudent() async {
    final pool = [
      for (final r in agent.students)
        if (r['online'] == true && inGroup(r)) r,
    ];
    if (pool.isEmpty) return;
    final r = pool[random.nextInt(pool.length)];
    final id = '${r['id']}';
    rebuild(() {
      selected
        ..clear()
        ..add(id);
      anchorId = id;
    });
    final again = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Học viên được chọn'),
        content: Text(
          registeredNames(agent)[id] ?? '${r['name']}',
          key: const ValueKey('random-name'),
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Chọn lại'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context, false);
              inspect(r);
            },
            child: const Text('Xem máy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
    if (again == true && mounted) await pickRandomStudent();
  }

  /// Whiteboard or annotation layer on the Teacher screen (docs/38).
  void openDrawWindow(String mode) {
    agent.pendingObserveFocus = 'draw';
    agent.command('draw_window', const [], {'mode': mode});
  }
}
