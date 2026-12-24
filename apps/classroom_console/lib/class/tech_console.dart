import 'package:flutter/material.dart';

/// Tech Console hardware & policy snapshot for one Student machine (M6).
class TechMachineInventory {
  const TechMachineInventory({
    required this.id,
    required this.name,
    required this.os,
    required this.cpuCores,
    required this.ramMb,
    this.printBlocked = false,
    this.opticalBlocked = false,
    this.keyMonitorOn = false,
  });

  final String id;
  final String name;
  final String os;
  final int cpuCores;
  final int ramMb;
  final bool printBlocked;
  final bool opticalBlocked;
  final bool keyMonitorOn;
}

/// Tech Console inventory list & multi-machine command runner panel.
class TechConsoleView extends StatefulWidget {
  const TechConsoleView({
    super.key,
    required this.machines,
    this.onRunMultiCommand,
  });

  final List<TechMachineInventory> machines;
  final void Function(String command, List<String> targets)? onRunMultiCommand;

  @override
  State<TechConsoleView> createState() => _TechConsoleViewState();
}

class _TechConsoleViewState extends State<TechConsoleView> {
  final _cmd = TextEditingController();

  @override
  void dispose() {
    _cmd.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cmd,
                  decoration: const InputDecoration(
                    hintText: 'Lệnh chạy trên nhiều máy (VD: ipconfig /flushdns)...',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () {
                  final text = _cmd.text.trim();
                  if (text.isEmpty) return;
                  widget.onRunMultiCommand?.call(
                    text,
                    widget.machines.map((m) => m.id).toList(),
                  );
                },
                icon: const Icon(Icons.terminal, size: 16),
                label: Text('Chạy (${widget.machines.length} máy)'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: widget.machines.length,
            itemExtent: 30,
            itemBuilder: (_, i) {
              final m = widget.machines[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Expanded(flex: 2, child: Text(m.name, overflow: TextOverflow.ellipsis)),
                    Expanded(flex: 2, child: Text(m.os, overflow: TextOverflow.ellipsis)),
                    Expanded(child: Text('${m.cpuCores}C')),
                    Expanded(child: Text('${(m.ramMb / 1024).toStringAsFixed(0)} GB')),
                    Expanded(
                      flex: 2,
                      child: Text(
                        [
                          if (m.printBlocked) 'NoPrint',
                          if (m.opticalBlocked) 'NoCD',
                          if (m.keyMonitorOn) 'KeyMon',
                        ].join(' · '),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
