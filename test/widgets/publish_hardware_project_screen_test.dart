import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/design_system/widgets/project_part_picker.dart';
import 'package:engibridge/screens/publish_hardware_project_screen.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

const cat = HardwareProjectCategory(id: 1, name: 'Embedded Systems');

class FakeDraftRepository extends HardwareProjectsRepository {
  FakeDraftRepository({this.withCover = false});
  final bool withCover;
  int creates = 0, revision = 0, submissions = 0, componentWrites = 0;
  Map<String, dynamic> saved = {};
  final List<Map<String, dynamic>> parts = [];

  HardwareProject get draft => HardwareProject(id: 'draft', title: 'CNC prototype',
    type: 'GRADUATION', category: cat, ownerName: 'Student',
    shortDescription: 'Dual head build', description: 'Prototype with two synchronized heads',
    status: 'DRAFT', revision: revision);

  @override
  Future<List<Map<String, dynamic>>> availableParts() async => [
    {'componentName': 'Arduino Uno', 'catalogComponentId': 'uno', 'source': 'Catalog'},
    {'componentName': 'Raspberry Pi', 'catalogComponentId': 'pi', 'source': 'Catalog'},
  ];
  @override
  Future<HardwareProject> createFullDraft(Map<String, dynamic> body) async {
    creates++; saved = body; return draft;
  }
  @override
  Future<HardwareProject> detail(String id, {bool mine = false}) async => draft;
  @override
  Future<List<Map<String, dynamic>>> ownerComponents(String id) async =>
    withCover ? [{'componentName': 'Arduino Uno', 'quantity': 2, 'notes': ''}] : [];
  @override
  Future<Map<String, dynamic>> privateContent(String id, String suffix) async =>
    suffix == '/private-images' ? {'items': withCover ? [
      {'id': 'image', 'url': '/private-image', 'isCover': true},
    ] : []} : {'videos': [], 'resources': []};
  @override
  Future<Uint8List> privateImage(String path) async => base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR1sAAAAASUVORK5CYII=');
  @override
  Future<Map<String, dynamic>> mutate(String id, String suffix, int revision,
      {String method = 'PATCH', Map<String, dynamic> data = const {}}) async {
    expect(revision, this.revision);
    this.revision++;
    if (suffix.isEmpty) saved = data;
    if (suffix == '/components') {
      componentWrites++;
      parts
        ..clear()
        ..addAll(projectRows(data['components']));
      return {'revision': this.revision, 'items': parts};
    }
    if (suffix == '/submit') submissions++;
    return {'revision': this.revision};
  }
}

Future<void> tapVisible(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('review distinguishes visited steps from completed requirements', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = FakeDraftRepository();
    await tester.pumpWidget(MaterialApp(home: PublishHardwareProjectScreen(
      repository: repo, categories: const [cat], initial: repo.draft)));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tapVisible(tester, 'Save & continue');
    }
    expect(find.byTooltip('Basic information: Complete'), findsOneWidget);
    expect(find.byTooltip('Project details: Complete'), findsOneWidget);
    expect(find.byTooltip('Hardware components: Incomplete'), findsOneWidget);
    expect(find.byTooltip('Media & resources: Incomplete'), findsOneWidget);
    expect(find.text('Required information is missing'), findsOneWidget);
    await tapVisible(tester, 'Submit for review');
    expect(find.text('Add at least one hardware component.'), findsOneWidget);
    expect(repo.submissions, 0);
    expect(tester.takeException(), isNull);
  });


  testWidgets('changing editor steps returns to the top and preserves entered data', (tester) async {
    final repo = FakeDraftRepository(withCover: true);
    await tester.pumpWidget(MaterialApp(home: PublishHardwareProjectScreen(
      repository: repo, categories: const [cat], initial: repo.draft)));
    await tester.pumpAndSettle();
    final title = find.widgetWithText(TextField, 'Project title *');
    await tester.enterText(title, 'Updated CNC prototype');
    await tester.ensureVisible(find.widgetWithText(TextField, 'Short description *'));
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Save & continue');
    expect(find.text('Step 2 of 5 · Project details').hitTestable(), findsOneWidget);
    expect(find.text('2 / 5'), findsOneWidget);
    await tapVisible(tester, 'Back');
    expect(find.text('Step 1 of 5 · Basic information').hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(title).controller!.text, 'Updated CNC prototype');
    expect(repo.saved['title'], 'Updated CNC prototype');
    expect(tester.takeException(), isNull);
  });

  testWidgets('media step shows the existing cover and multi-image upload action', (tester) async {
    final repo = FakeDraftRepository(withCover: true);
    await tester.pumpWidget(MaterialApp(home: PublishHardwareProjectScreen(
      repository: repo, categories: const [cat], initial: repo.draft)));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tapVisible(tester, 'Save & continue');
    }
    expect(find.text('4 / 5'), findsOneWidget);
    expect(find.text('Cover'), findsOneWidget);
    expect(find.text('Upload images'), findsOneWidget);
    expect(find.textContaining('Select multiple images at once'), findsOneWidget);
    expect(find.text('Upload MP4'), findsOneWidget);
    expect(find.text('Upload PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('part picker selects multiple real catalog rows in one operation', (tester) async {
    final repo = FakeDraftRepository();
    List<Map<String, dynamic>>? selected;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () async {
        selected = await showDialog<List<Map<String, dynamic>>>(context: context,
          builder: (_) => ProjectPartPicker(repository: repo, capacity: 5));
      }, child: const Text('Open picker'))))));
    await tapVisible(tester, 'Open picker');
    await tapVisible(tester, 'Arduino Uno');
    await tapVisible(tester, 'Raspberry Pi');
    await tapVisible(tester, 'Add selected (2)');
    expect(selected!.map((row) => row['catalogComponentId']), ['uno', 'pi']);
    expect(selected!.every((row) => row['quantity'] == 1), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('publish actions stay visible while the form scrolls', (tester) async {
    final repo = FakeDraftRepository();
    await tester.pumpWidget(MaterialApp(home: PublishHardwareProjectScreen(
      repository: repo, categories: const [cat])));
    await tester.pumpAndSettle();
    final next = find.text('Save & continue');
    final before = tester.getRect(next);
    expect(before.bottom, lessThanOrEqualTo(600));
    final summary = find.widgetWithText(TextField, 'Short description *');
    await tester.ensureVisible(summary);
    await tester.pumpAndSettle();
    expect(tester.getRect(next), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('creates one draft, saves details and custom components, blocks incomplete submission', (tester) async {
    final repo = FakeDraftRepository();
    await tester.pumpWidget(MaterialApp(home: PublishHardwareProjectScreen(repository: repo, categories: const [cat])));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Project title *'), 'CNC prototype');
    final category = find.byType(DropdownButtonFormField<int>);
    await tester.ensureVisible(category);
    await tester.pumpAndSettle();
    expect(category.hitTestable(), findsOneWidget);
    await tester.tap(category);
    await tester.pumpAndSettle();
    final option = find.text(cat.name).last;
    expect(option.hitTestable(), findsOneWidget);
    await tester.tap(option);
    await tester.pumpAndSettle();
    final summary = find.widgetWithText(TextField, 'Short description *');
    await tester.ensureVisible(summary);
    await tester.enterText(summary, 'Dual head build');
    await tapVisible(tester, 'Save & continue');
    expect(repo.creates, 1);
    expect(repo.saved['title'], 'CNC prototype');
    final description = find.widgetWithText(TextField, 'Full description *');
    await tester.ensureVisible(description);
    await tester.enterText(description, 'Prototype with two synchronized heads');
    await tapVisible(tester, 'Save & continue');
    expect(repo.saved['description'], contains('synchronized'));
    await tapVisible(tester, 'Add hardware component');
    await tapVisible(tester, 'Custom');
    await tester.enterText(find.widgetWithText(TextField, 'Component name'), 'Arduino Uno');
    await tester.enterText(find.widgetWithText(TextField, 'Quantity'), '2');
    await tapVisible(tester, 'Save component');
    final plus = find.byTooltip('Increase quantity');
    await tester.ensureVisible(plus);
    await tester.tap(plus);
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Save & continue');
    expect(repo.componentWrites, 1);
    expect(repo.parts.single['quantity'], 3);
    await tapVisible(tester, 'Save & continue');
    await tapVisible(tester, 'Submit for review');
    expect(find.text('Upload at least one image and select a cover.'), findsOneWidget);
    expect(repo.submissions, 0);
    expect(repo.creates, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('resumes a complete draft and submits its existing revision', (tester) async {
    final repo = FakeDraftRepository(withCover: true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) =>
      TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) =>
        PublishHardwareProjectScreen(repository: repo, categories: const [cat], initial: repo.draft))),
        child: const Text('Resume draft'))))));
    await tapVisible(tester, 'Resume draft');
    for (var i = 0; i < 4; i++) {
      await tapVisible(tester, 'Save & continue');
    }
    expect(find.text('Ready for review'), findsOneWidget);
    await tapVisible(tester, 'Submit for review');
    await tapVisible(tester, 'Submit');
    expect(repo.creates, 0);
    expect(repo.submissions, 1);
    expect(repo.componentWrites, 0);
    expect(find.text('Resume draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
