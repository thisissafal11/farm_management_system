import 'package:flutter/material.dart';
import 'api.dart';
import 'editor.dart';
import 'modules.dart';
import 'shared.dart';

class Records extends StatefulWidget {
  const Records(this.api, this.farm, this.module, {super.key});
  final Api api;
  final Data farm;
  final Module module;
  @override
  State<Records> createState() => _RecordsState();
}

class _RecordsState extends State<Records> {
  Module get module => widget.module;
  bool get team => module.path == 'members';
  bool get editable =>
      team ? widget.farm['role'] == 'OWNER' : widget.farm['role'] != 'VIEWER';
  String get path => "farms/${widget.farm['id']}/${module.path}";
  late Future<List<Data>> future = widget.api.list(path);
  String query = '';
  bool openOnly = false;
  final pending = <int>{};

  Future<void> refresh() async {
    setState(() {
      future = widget.api.list(path);
    });
    try {
      await future;
    } catch (_) {
      /* Load shows the retry action. */
    }
  }

  Future<void> edit([Data? item]) async {
    final changed = await editRecord(
      context,
      widget.api,
      module,
      farm: widget.farm['id'],
      record: item,
      readOnly: !editable || item?['role'] == 'OWNER',
    );
    if (mounted && changed) refresh();
  }

  Future<void> toggle(Data row) async {
    final int id = row['id'];
    setState(() => pending.add(id));
    try {
      await widget.api.request('PUT', '$path/$id', {
        ...module.payload(row),
        'status': row['status'] == 'DONE' ? 'OPEN' : 'DONE',
      });
      if (mounted) await refresh();
    } catch (e) {
      if (mounted) notice(context, e);
    } finally {
      if (mounted) setState(() => pending.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = module.path == 'tasks';
    return Scaffold(
      appBar: AppBar(title: Text(module.name)),
      floatingActionButton: editable
          ? FloatingActionButton.extended(
              backgroundColor: pine,
              foregroundColor: Colors.white,
              onPressed: () => edit(),
              icon: const Icon(Icons.add),
              label: Text('Add ${module.singular}'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search records',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) =>
                        setState(() => query = v.trim().toLowerCase()),
                  ),
                ),
                if (tasks) ...[
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('Open'),
                    selected: openOnly,
                    onSelected: (v) => setState(() => openOnly = v),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: Load(future, refresh, (rows) {
              final filtered = rows
                  .where(
                    (r) =>
                        (!openOnly ||
                            ['OPEN', 'IN_PROGRESS'].contains(r['status'])) &&
                        r.values.join(' ').toLowerCase().contains(query),
                  )
                  .toList();
              return RefreshIndicator(
                onRefresh: refresh,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                  itemCount: filtered.isEmpty ? 1 : filtered.length,
                  itemBuilder: (context, i) {
                    if (filtered.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 75),
                        child: Column(
                          children: [
                            BadgeIcon(module.icon),
                            const SizedBox(height: 16),
                            Text(
                              rows.isEmpty
                                  ? 'No records yet'
                                  : 'No matching records',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (rows.isEmpty && editable)
                              TextButton(
                                onPressed: () => edit(),
                                child: Text('Add the first ${module.singular}'),
                              ),
                          ],
                        ),
                      );
                    }
                    final item = filtered[i];
                    final detail = module.detail(item);
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),
                        leading: tasks
                            ? Checkbox(
                                value: item['status'] == 'DONE',
                                onChanged:
                                    editable &&
                                        !pending.contains(item['id']) &&
                                        item['status'] != 'CANCELLED'
                                    ? (_) => toggle(item)
                                    : null,
                              )
                            : BadgeIcon(module.icon),
                        title: Text(
                          module.title(item),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: detail.isEmpty
                            ? null
                            : Text(
                                detail,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => edit(item),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
