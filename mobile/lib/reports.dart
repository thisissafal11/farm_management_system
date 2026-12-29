import 'package:flutter/material.dart';
import 'api.dart';
import 'modules.dart';
import 'shared.dart';

class Reports extends StatefulWidget {
  const Reports(this.api, this.farm, {super.key});
  final Api api;
  final int farm;
  @override
  State<Reports> createState() => _ReportsState();
}

class _ReportsState extends State<Reports> {
  final today = DateTime.now();
  late DateTimeRange range = DateTimeRange(
    start: DateTime(today.year, today.month),
    end: today,
  );
  late Future<Data> future = load();
  Future<Data> load() => widget.api.get(
    'farms/${widget.farm}/reports?from=${day(range.start)}&to=${day(range.end)}',
  );
  void refresh() => setState(() {
    future = load();
  });

  Future<void> dates() async {
    final choice = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      initialDateRange: range,
    );
    if (mounted && choice != null) {
      range = choice;
      refresh();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: OutlinedButton.icon(
          onPressed: dates,
          icon: const Icon(Icons.date_range),
          label: Text('${day(range.start)}   –   ${day(range.end)}'),
        ),
      ),
      Expanded(
        child: Load(
          future,
          refresh,
          (data) => ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              const Heading('Cash flow'),
              if (data['totals'].isEmpty)
                const Text('No transactions in this period.'),
              for (final row in data['totals'])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Landscape(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'NET BALANCE',
                          style: TextStyle(
                            letterSpacing: 1.4,
                            fontSize: 11,
                            color: gold,
                          ),
                        ),
                        Text(
                          "${row['currency']} ${row['net']}",
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text("Income   ${row['income']}"),
                        Text("Expenses   ${row['expenses']}"),
                      ],
                    ),
                  ),
                ),
              if (data['categories'].isNotEmpty) const Heading('By category'),
              for (final row in data['categories'])
                Card(
                  child: ListTile(
                    title: Text(row['category']),
                    subtitle: Text(pretty(row['kind'])),
                    trailing: Text("${row['currency']} ${row['amount']}"),
                  ),
                ),
              const Heading('Harvest totals'),
              if (data['harvests'].isEmpty)
                const Text('No harvests in this period.'),
              for (final row in data['harvests'])
                Card(
                  child: ListTile(
                    leading: const BadgeIcon(Icons.grass),
                    title: Text(row['cropType']),
                    trailing: Text("${row['quantity']} ${row['unit']}"),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}
