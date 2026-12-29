import 'package:flutter/material.dart';
import 'api.dart';

enum InputKind { text, decimal, date, time, notes, choice, link }

class Input {
  const Input(
    this.key,
    this.label, {
    this.kind = InputKind.text,
    this.optional = false,
    this.options = const [],
    this.link,
    this.initial,
    this.max = 150,
  });
  final String key, label;
  final String? link, initial;
  final List<String> options;
  final InputKind kind;
  final bool optional;
  final int max;
}

class Module {
  const Module(this.path, this.name, this.singular, this.icon, this.inputs);
  final String path, name, singular;
  final IconData icon;
  final List<Input> inputs;

  String title(Data d) => switch (path) {
    'crops' => '${d['cropType']} · ${d['fieldName']}',
    'harvests' => '${d['cropType']} · ${d['quantity']} ${d['unit']}',
    'livestock' => '${d['tagNo']} · ${d['species']}',
    'health' => '${d['tagNo']} · ${d['checkDate']}',
    'inventory' => '${d['name']} · ${d['balance']} ${d['unit']}',
    'movements' =>
      "${d['itemName']} · ${d['movementType'] == 'IN' ? '+' : '−'}${d['quantity']} ${d['unit']}",
    'finance' =>
      "${d['category']} · ${d['kind'] == 'INCOME' ? '+' : '−'}${d['currency']} ${d['amount']}",
    _ => d['name'] ?? d['title'] ?? name,
  };

  String detail(Data d) {
    final fields = switch (path) {
      'farms' => ['location', 'area', 'role'],
      'fields' => ['area', 'soilType'],
      'seasons' => ['startDate', 'endDate'],
      'crops' => ['variety', 'seasonName', 'status', 'expectedHarvest'],
      'harvests' => ['fieldName', 'harvestDate'],
      'livestock' => ['breed', 'status'],
      'health' => ['diagnosis', 'treatment', 'nextCheck'],
      'inventory' => ['category', 'reorderLevel'],
      'movements' => ['occurredAt'],
      'activities' => ['occurredAt', 'cropType', 'tagNo', 'notes'],
      'tasks' => ['status', 'priority', 'assignee', 'dueAt'],
      'finance' => ['transactionDate', 'notes'],
      'members' => ['email', 'role'],
      _ => <String>[],
    };
    return [
      for (final key in fields)
        if (d[key] != null && d[key] != '') display(key, d[key]),
    ].join('  ·  ');
  }

  Data payload(Data d) => {for (final input in inputs) input.key: d[input.key]};
}

String display(String key, dynamic value) {
  final v = value.toString();
  return switch (key) {
    'area' => '$v ha',
    'reorderLevel' => 'Reorder at $v',
    'nextCheck' => 'Next $v',
    'expectedHarvest' => 'Harvest $v',
    'occurredAt' || 'dueAt' => v.replaceFirst('T', ' ').substring(0, 16),
    'role' || 'priority' || 'status' || 'kind' || 'movementType' => pretty(v),
    _ => v,
  };
}

String pretty(String text) => text.isEmpty
    ? ''
    : text[0] + text.substring(1).toLowerCase().replaceAll('_', ' ');
String day(DateTime value) => value.toIso8601String().substring(0, 10);

const area = Input(
  'area',
  'Area (ha)',
  kind: InputKind.decimal,
  optional: true,
);
const unit = Input('unit', 'Unit', max: 30);
const notes = Input(
  'notes',
  'Notes',
  kind: InputKind.notes,
  optional: true,
  max: 1000,
);
const quantity = Input('quantity', 'Quantity', kind: InputKind.decimal);
const occurred = Input(
  'occurredAt',
  'Date and time',
  kind: InputKind.time,
  initial: 'now',
);
const farmModule = Module('farms', 'Farms', 'farm', Icons.cottage_outlined, [
  Input('name', 'Farm name'),
  Input('location', 'Location', optional: true, max: 255),
  area,
]);
const modules = <String, Module>{
  'fields': Module('fields', 'Fields', 'field', Icons.grid_view_outlined, [
    Input('name', 'Field name'),
    area,
    Input('soilType', 'Soil type', optional: true, max: 100),
  ]),
  'seasons': Module('seasons', 'Seasons', 'season', Icons.sunny_snowing, [
    Input('name', 'Season name', max: 100),
    Input('startDate', 'Start date', kind: InputKind.date, optional: true),
    Input('endDate', 'End date', kind: InputKind.date, optional: true),
  ]),
  'crops': Module('crops', 'Crops', 'crop', Icons.grass, [
    Input('cropType', 'Crop type', max: 100),
    Input('variety', 'Variety', max: 100, optional: true),
    Input('fieldId', 'Field', kind: InputKind.link, link: 'fields'),
    Input(
      'seasonId',
      'Season',
      kind: InputKind.link,
      link: 'seasons',
      optional: true,
    ),
    Input(
      'plantingDate',
      'Planting date',
      kind: InputKind.date,
      optional: true,
    ),
    Input(
      'expectedHarvest',
      'Expected harvest',
      kind: InputKind.date,
      optional: true,
    ),
    Input(
      'status',
      'Status',
      kind: InputKind.choice,
      options: ['PLANNED', 'GROWING', 'HARVESTED', 'FAILED'],
    ),
  ]),
  'harvests':
      Module('harvests', 'Harvests', 'harvest', Icons.agriculture_outlined, [
        Input('cropId', 'Crop', kind: InputKind.link, link: 'crops'),
        Input(
          'harvestDate',
          'Harvest date',
          kind: InputKind.date,
          initial: 'now',
        ),
        quantity,
        unit,
      ]),
  'livestock': Module('livestock', 'Livestock', 'animal', Icons.pets_outlined, [
    Input('tagNo', 'Tag number', max: 100),
    Input('species', 'Species', max: 100),
    Input('breed', 'Breed', optional: true, max: 100),
    Input('birthDate', 'Birth date', kind: InputKind.date, optional: true),
    Input(
      'status',
      'Status',
      kind: InputKind.choice,
      options: ['ACTIVE', 'SOLD', 'DECEASED'],
    ),
  ]),
  'health': Module(
    'health',
    'Health checks',
    'health check',
    Icons.health_and_safety_outlined,
    [
      Input('livestockId', 'Animal', kind: InputKind.link, link: 'livestock'),
      Input('checkDate', 'Check date', kind: InputKind.date, initial: 'now'),
      Input(
        'diagnosis',
        'Diagnosis',
        kind: InputKind.notes,
        optional: true,
        max: 500,
      ),
      Input(
        'treatment',
        'Treatment',
        kind: InputKind.notes,
        optional: true,
        max: 500,
      ),
      Input('nextCheck', 'Next check', kind: InputKind.date, optional: true),
    ],
  ),
  'inventory':
      Module('inventory', 'Inventory', 'item', Icons.inventory_2_outlined, [
        Input('name', 'Item name'),
        Input('category', 'Category', optional: true, max: 100),
        unit,
        Input(
          'reorderLevel',
          'Reorder level',
          kind: InputKind.decimal,
          optional: true,
        ),
      ]),
  'movements': Module(
    'movements',
    'Stock movements',
    'movement',
    Icons.swap_vert_rounded,
    [
      Input('itemId', 'Item', kind: InputKind.link, link: 'inventory'),
      Input(
        'movementType',
        'Direction',
        kind: InputKind.choice,
        options: ['IN', 'OUT'],
      ),
      quantity,
      occurred,
    ],
  ),
  'activities':
      Module('activities', 'Activities', 'activity', Icons.history_outlined, [
        Input('title', 'Title'),
        occurred,
        Input(
          'cropId',
          'Crop',
          kind: InputKind.link,
          link: 'crops',
          optional: true,
        ),
        Input(
          'livestockId',
          'Animal',
          kind: InputKind.link,
          link: 'livestock',
          optional: true,
        ),
        notes,
      ]),
  'tasks': Module('tasks', 'Tasks', 'task', Icons.task_alt_rounded, [
    Input('title', 'Task title'),
    Input('dueAt', 'Due date and time', kind: InputKind.time, optional: true),
    Input(
      'assignedTo',
      'Assigned to',
      kind: InputKind.link,
      link: 'members',
      optional: true,
    ),
    Input(
      'activityId',
      'Activity',
      kind: InputKind.link,
      link: 'activities',
      optional: true,
    ),
    Input(
      'priority',
      'Priority',
      kind: InputKind.choice,
      options: ['NORMAL', 'LOW', 'HIGH'],
    ),
    Input(
      'status',
      'Status',
      kind: InputKind.choice,
      options: ['OPEN', 'IN_PROGRESS', 'DONE', 'CANCELLED'],
    ),
  ]),
  'finance': Module(
    'finance',
    'Finances',
    'transaction',
    Icons.account_balance_wallet_outlined,
    [
      Input(
        'kind',
        'Type',
        kind: InputKind.choice,
        options: ['INCOME', 'EXPENSE'],
      ),
      Input('category', 'Category', max: 100),
      Input('amount', 'Amount', kind: InputKind.decimal),
      Input('currency', 'Currency code', max: 3, initial: 'NPR'),
      Input(
        'transactionDate',
        'Transaction date',
        kind: InputKind.date,
        initial: 'now',
      ),
      notes,
    ],
  ),
  'members': Module('members', 'Team', 'member', Icons.group_outlined, [
    Input('email', 'Registered email', max: 255),
    Input(
      'role',
      'Access',
      kind: InputKind.choice,
      options: ['VIEWER', 'EDITOR'],
    ),
  ]),
};
