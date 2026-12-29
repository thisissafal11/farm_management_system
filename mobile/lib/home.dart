import 'package:flutter/material.dart';
import 'api.dart';
import 'editor.dart';
import 'modules.dart';
import 'records.dart';
import 'reports.dart';
import 'shared.dart';

class Home extends StatefulWidget {
  const Home(this.api, {super.key});
  final Api api;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late Future<List<Data>> farms = widget.api.list('farms');
  int? selected;
  int tab = 0;
  bool loggingOut = false;

  void refresh() => setState(() {
    farms = widget.api.list('farms');
  });
  Future<void> signOut() async {
    setState(() => loggingOut = true);
    try {
      await widget.api.signOut();
    } catch (e) {
      if (mounted) notice(context, e);
    }
  }

  Future<void> editFarm([Data? farm]) async {
    if (await editRecord(context, widget.api, farmModule, record: farm) &&
        mounted) {
      selected = farm?['id'];
      tab = 0;
      refresh();
    }
  }

  Future<void> choose(List<Data> rows, Data current) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            Text('Your farms', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            for (final row in rows)
              Card(
                child: ListTile(
                  leading: Icon(
                    row == current
                        ? Icons.check_circle
                        : Icons.cottage_outlined,
                    color: pine,
                  ),
                  title: Text(row['name']),
                  subtitle: Text(farmModule.detail(row)),
                  trailing: row['role'] == 'OWNER'
                      ? IconButton(
                          tooltip: 'Edit farm',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () =>
                              Navigator.pop(ctx, -(row['id'] as int)),
                        )
                      : null,
                  onTap: () => Navigator.pop(ctx, row['id']),
                ),
              ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, 0),
              icon: const Icon(Icons.add),
              label: const Text('Add farm'),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, current['id']),
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh farms'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice <= 0) {
      await editFarm(
        choice == 0 ? null : rows.firstWhere((f) => f['id'] == -choice),
      );
    } else {
      selected = choice;
      tab = 0;
      refresh();
    }
  }

  Future<void> open(Data farm, String path) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Records(widget.api, farm, modules[path]!),
      ),
    );
    if (mounted) refresh();
  }

  Widget get logout => IconButton(
    tooltip: 'Sign out',
    onPressed: loggingOut ? null : signOut,
    icon: const Icon(Icons.logout),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Load(farms, refresh, (rows) {
      if (rows.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: const Text('FarmMS'), actions: [logout]),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Landscape(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.cottage_outlined, size: 42, color: gold),
                        SizedBox(height: 12),
                        Text(
                          'Your first farm',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Add a farm to start tracking fields, animals, tasks and finances.',
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => editFarm(),
                    icon: const Icon(Icons.add),
                    label: const Text('Add farm'),
                  ),
                  const Heading('Joining a team?'),
                  Text(
                    'Ask the farm owner to add ${widget.api.email}, then refresh.',
                  ),
                  TextButton.icon(
                    onPressed: refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh farms'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      final farm = rows.firstWhere(
        (f) => f['id'] == selected,
        orElse: () => rows.first,
      );
      selected = farm['id'];
      void go(String key) => open(farm, key);
      return Scaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: () => choose(rows, farm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.eco, color: pine),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(farm['name'], overflow: TextOverflow.ellipsis),
                ),
                const Icon(Icons.expand_more),
              ],
            ),
          ),
          actions: [logout],
        ),
        body: SafeArea(
          child: switch (tab) {
            0 => Overview(widget.api, farm, go, refresh),
            1 => Directory(go),
            _ => Reports(widget.api, farm['id']),
          },
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => setState(() => tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Overview',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view),
              label: 'Records',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Reports',
            ),
          ],
        ),
      );
    }),
  );
}

class Directory extends StatelessWidget {
  const Directory(this.go, {super.key});
  final void Function(String) go;
  static const groups = {
    'Land & crops': ['fields', 'seasons', 'crops', 'harvests'],
    'Animals': ['livestock', 'health'],
    'Supplies': ['inventory', 'movements'],
    'Farm operations': ['tasks', 'activities', 'finance', 'members'],
  };
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
    children: [
      for (final group in groups.entries) ...[
        Heading(group.key),
        for (final key in group.value)
          Card(
            child: ListTile(
              leading: Icon(modules[key]!.icon, color: pine),
              title: Text(modules[key]!.name),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => go(key),
            ),
          ),
      ],
    ],
  );
}

class Overview extends StatefulWidget {
  const Overview(this.api, this.farm, this.go, this.reloadFarms, {super.key});
  final Api api;
  final Data farm;
  final void Function(String) go;
  final VoidCallback reloadFarms;
  @override
  State<Overview> createState() => _OverviewState();
}

class _OverviewState extends State<Overview> {
  late Future<Data> future = load();
  Future<Data> load() => widget.api.get("farms/${widget.farm['id']}/dashboard");
  Future<void> refresh() async {
    setState(() {
      future = load();
    });
    try {
      await future;
    } catch (_) {
      /* Load displays errors. */
    }
  }

  Widget metric(String key, Data data) {
    final module = modules[key]!;
    return Card(
      child: InkWell(
        onTap: () => widget.go(key),
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(module.icon, color: pine),
                  const Spacer(),
                  Text(
                    '${data[key]}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 23,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                module.name,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget alert(
    String key,
    String title,
    String subtitle, {
    bool urgent = false,
  }) => Card(
    child: ListTile(
      leading: BadgeIcon(modules[key]!.icon, color: urgent ? gold : mint),
      title: Text(title),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => widget.go(key),
    ),
  );

  @override
  Widget build(BuildContext context) => Load(future, widget.reloadFarms, (d) {
    final count = d['openTasks'];
    final farm = widget.farm;
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Landscape(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  farmModule.detail(farm),
                  style: const TextStyle(
                    color: Color(0xffd0e8d7),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  "$count open task${count == 1 ? '' : 's'}",
                  style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: ink,
                    minimumSize: const Size(70, 40),
                  ),
                  onPressed: () => widget.go('tasks'),
                  label: const Text('View tasks'),
                  icon: const Icon(Icons.arrow_forward, size: 18),
                ),
              ],
            ),
          ),
          const Heading('Farm overview'),
          for (final pair in const [
            ['fields', 'crops'],
            ['livestock', 'inventory'],
          ])
            Row(
              children: [
                Expanded(child: metric(pair.first, d)),
                const SizedBox(width: 10),
                Expanded(child: metric(pair.last, d)),
              ],
            ),
          if (d['lowStock'].isNotEmpty || d['healthChecks'].isNotEmpty) ...[
            const Heading('Needs attention'),
            for (final item in d['lowStock'])
              alert(
                'inventory',
                item['name'],
                "Low stock · ${item['balance']} ${item['unit']}",
                urgent: true,
              ),
            for (final item in d['healthChecks'])
              alert(
                'health',
                "Check ${item['tagNo']}",
                "Due ${item['nextCheck']}",
                urgent: true,
              ),
          ],
          const Heading('Up next'),
          if (count == 0) alert('tasks', 'No open tasks', 'View the task list'),
          for (final task in d['nextTasks'])
            alert(
              'tasks',
              task['title'],
              [
                if (task['dueAt'] != null) display('dueAt', task['dueAt']),
                if (task['assignee'] != null) task['assignee'],
                pretty(task['priority']),
              ].join(' · '),
              urgent:
                  task['dueAt'] != null &&
                  DateTime.parse(task['dueAt']).isBefore(DateTime.now()),
            ),
        ],
      ),
    );
  });
}
