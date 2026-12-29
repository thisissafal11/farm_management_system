import 'package:flutter/material.dart';
import 'api.dart';
import 'modules.dart';
import 'shared.dart';

Future<bool> editRecord(
  BuildContext context,
  Api api,
  Module module, {
  int? farm,
  Data? record,
  bool readOnly = false,
}) async {
  final result = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (_) =>
          Editor(api, module, farm: farm, record: record, readOnly: readOnly),
    ),
  );
  return result == true;
}

class Editor extends StatefulWidget {
  const Editor(
    this.api,
    this.module, {
    super.key,
    this.farm,
    this.record,
    this.readOnly = false,
  });
  final Api api;
  final Module module;
  final int? farm;
  final Data? record;
  final bool readOnly;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  final Data values = {};
  final Map<String, TextEditingController> controllers = {};
  late Future<Map<String, List<Data>>> links;
  bool busy = false;
  String get path => widget.farm == null
      ? 'farms'
      : 'farms/${widget.farm}/${widget.module.path}';
  bool get editing => widget.record != null;

  @override
  void initState() {
    super.initState();
    for (final input in widget.module.inputs) {
      dynamic value = widget.record?[input.key];
      if (!editing) {
        value = input.initial ?? input.options.firstOrNull;
        if (input.initial == 'now') {
          final now = DateTime.now();
          value = input.kind == InputKind.date
              ? day(now)
              : now.toIso8601String().substring(0, 16);
        }
      }
      values[input.key] = value;
      controllers[input.key] = TextEditingController(
        text: value == null ? '' : displayValue(input, value),
      );
    }
    links = loadLinks();
  }

  String displayValue(Input input, dynamic value) =>
      input.kind == InputKind.time ? display('dueAt', value) : value.toString();

  Future<Map<String, List<Data>>> loadLinks() async {
    final names = widget.module.inputs
        .map((i) => i.link)
        .whereType<String>()
        .toSet();
    final rows = await Future.wait(
      names.map((name) => widget.api.list('farms/${widget.farm}/$name')),
    );
    return Map.fromIterables(names, rows);
  }

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save({bool delete = false}) async {
    if (busy || (!delete && !form.currentState!.validate())) return;
    if (delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            widget.module.path == 'members'
                ? 'Remove member?'
                : 'Delete ${widget.module.singular}?',
          ),
          content: Text(widget.module.title(widget.record!)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() => busy = true);
    try {
      await widget.api.request(
        delete
            ? 'DELETE'
            : editing
            ? 'PUT'
            : 'POST',
        editing ? '$path/${widget.record!['id']}' : path,
        delete ? null : values,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        notice(context, e);
      }
    }
  }

  Future<void> pick(Input input) async {
    final current =
        DateTime.tryParse(values[input.key] ?? '') ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (!mounted || date == null) return;
    String value = day(date);
    if (input.kind == InputKind.time) {
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(current),
      );
      if (!mounted || t == null) return;
      value = DateTime(
        date.year,
        date.month,
        date.day,
        t.hour,
        t.minute,
      ).toIso8601String().substring(0, 16);
    }
    setState(() {
      values[input.key] = value;
      controllers[input.key]!.text = displayValue(input, value);
    });
  }

  Widget field(Input input, Map<String, List<Data>> refs) {
    final key = input.key;
    final locked = widget.readOnly || (editing && key == 'email');
    final label = input.label + (input.optional ? ' (optional)' : '');
    final decoration = InputDecoration(labelText: label, counterText: '');
    if (input.link != null || input.kind == InputKind.choice) {
      final module = modules[input.link];
      final rows = refs[input.link] ?? [];
      if (module != null &&
          rows.isEmpty &&
          !input.optional &&
          !widget.readOnly) {
        return Card(
          child: ListTile(
            title: Text('Add a ${module.singular} first'),
            trailing: const Icon(Icons.add),
            onTap: () async {
              final added = await editRecord(
                context,
                widget.api,
                module,
                farm: widget.farm,
              );
              if (added && mounted) {
                setState(() {
                  links = loadLinks();
                });
              }
            },
          ),
        );
      }
      final items = <DropdownMenuItem<Object>>[
        if (input.optional)
          const DropdownMenuItem(value: null, child: Text('None')),
        if (key == 'role' && values[key] == 'OWNER')
          const DropdownMenuItem(value: 'OWNER', child: Text('Owner')),
        for (final option in input.options)
          DropdownMenuItem(value: option, child: Text(pretty(option))),
        for (final row in rows)
          DropdownMenuItem(
            value: row['id'],
            child: Text(
              '${module!.title(row)} · #${row['id']}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ];
      final initial = items.any((i) => i.value == values[key])
          ? values[key]
          : null;
      return DropdownButtonFormField<Object>(
        isExpanded: true,
        initialValue: initial,
        decoration: decoration,
        items: items,
        onChanged: locked ? null : (v) => values[key] = v,
        validator: (v) => !input.optional && v == null
            ? 'Choose ${input.label.toLowerCase()}'
            : null,
      );
    }
    final date = input.kind == InputKind.date || input.kind == InputKind.time;
    final number = input.kind == InputKind.decimal;
    return TextFormField(
      controller: controllers[key],
      readOnly: date || locked,
      maxLength: input.max,
      maxLines: input.kind == InputKind.notes ? 3 : 1,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : key == 'email'
          ? TextInputType.emailAddress
          : null,
      textCapitalization: key == 'currency'
          ? TextCapitalization.characters
          : TextCapitalization.none,
      decoration: date
          ? decoration.copyWith(
              prefixIcon: const Icon(Icons.calendar_today_outlined),
              suffixIcon: input.optional && !locked && values[key] != null
                  ? IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        values[key] = null;
                        controllers[key]!.clear();
                      }),
                    )
                  : null,
            )
          : decoration,
      onTap: date && !locked ? () => pick(input) : null,
      onChanged: (v) => values[key] = v.trim().isEmpty ? null : v.trim(),
      validator: (v) {
        final raw = v!.trim();
        if (raw.isEmpty) {
          return input.optional ? null : 'Enter ${input.label.toLowerCase()}';
        }
        if (number) {
          final n = num.tryParse(raw);
          if (n == null ||
              !n.isFinite ||
              n < 0 ||
              ((key == 'amount' || key == 'quantity') && n == 0)) {
            return 'Enter a valid ${input.label.toLowerCase()}';
          }
        }
        if (key == 'currency' && !RegExp(r'^[a-zA-Z]{3}$').hasMatch(raw)) {
          return 'Use three letters';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.module;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            "${widget.readOnly
                ? 'View'
                : editing
                ? 'Edit'
                : 'Add'} ${m.singular}",
          ),
          actions: [
            if (editing && !widget.readOnly)
              IconButton(
                tooltip: m.path == 'members' ? 'Remove' : 'Delete',
                onPressed: busy ? null : () => save(delete: true),
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: Load(
          links,
          () => setState(() {
            links = loadLinks();
          }),
          (refs) {
            final blocked = m.inputs.any(
              (i) => !i.optional && i.link != null && refs[i.link]!.isEmpty,
            );
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final input in m.inputs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: field(input, refs),
                        ),
                      if (!widget.readOnly)
                        FilledButton(
                          onPressed: busy || blocked ? null : () => save(),
                          child: Text(busy ? 'Saving…' : 'Save'),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
