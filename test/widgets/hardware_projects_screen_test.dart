import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/models/hardware_project.dart';
import 'package:engibridge/design_system/widgets/hardware_project_visuals.dart';
import 'package:engibridge/design_system/widgets/engi_browse_layout.dart';
import 'package:engibridge/design_system/widgets/engi_details_layout.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_header.dart';
import 'package:engibridge/screens/hardware_projects_screen.dart';
import 'package:engibridge/screens/admin_project_reviews.dart';
import 'package:engibridge/screens/project_overview_sections.dart';
import 'package:engibridge/services/hardware_projects_repository.dart';

const category = HardwareProjectCategory(id: 1, name: 'Embedded Systems');
const sample = HardwareProject(id: 'project-1', title: 'Arduino robot', type: 'PERSONAL',
  category: category, ownerName: 'Student', shortDescription: 'Real robot');
class FakeProjects extends HardwareProjectsRepository {
  FakeProjects({this.empty = false});
  final bool empty;
  bool lastMine = false;
  String lastQuery = '';
  int? lastCategory;
  @override
  Future<List<HardwareProjectCategory>> categories() async => [category];
  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1, String query = '',
    int? categoryId, String? type}) async {
    lastMine = mine;
    lastQuery = query;
    lastCategory = categoryId;
    return HardwareProjectPage(items: empty || mine ? [] : [sample], hasMore: false);
  }
  @override
  Future<HardwareProject> detail(String id, {bool mine = false}) async => sample;
}
const ownedProject = HardwareProject(id: 'owned-project', title: 'Owned CNC', type: 'PERSONAL',
  category: category, ownerName: 'Student', status: 'APPROVED', revision: 4);

class FakeManagedProjects extends FakeProjects {
  bool archived = false;
  int? archivedRevision;

  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1, String query = '',
    int? categoryId, String? type}) async =>
    HardwareProjectPage(items: mine ? (archived ? [] : [ownedProject]) : [sample], hasMore: false);

  @override
  Future<Map<String, dynamic>> mutate(String id, String suffix, int revision,
    {String method = 'PATCH', Map<String, dynamic> data = const {}}) async {
    expect(id, ownedProject.id);
    expect(suffix, '/archive');
    archived = true;
    archivedRevision = revision;
    return {'archived': true, 'revision': revision + 1};
  }
}

class FakeSavedProjects extends FakeProjects {
  final bookmarks = <String>{};

  @override
  Future<Set<String>> savedIds() async => Set.of(bookmarks);

  @override
  Future<void> setSaved(String id, bool saved) async {
    if (saved) {
      bookmarks.add(id);
    } else {
      bookmarks.remove(id);
    }
  }

  @override
  Future<HardwareProjectPage> savedPage({int page = 1, String query = '',
      int? categoryId, String? type}) async => HardwareProjectPage(
    items: bookmarks.contains(sample.id) ? [sample] : [], hasMore: false);
}

class FakeProjectParts extends HardwareProjectsRepository {
  @override
  Future<List<Map<String, dynamic>>> ownerComponents(String id) async => [
    {'componentName': 'Raspberry Pi', 'quantity': 1},
    {'componentName': 'Arduino Uno', 'quantity': 2, 'catalogComponentId': 42},
  ];

  @override
  Future<List<Map<String, dynamic>>> availableParts() async => [
    {'componentName': 'Arduino Uno', 'catalogComponentId': 42},
    {'componentName': 'Raspberry Pi Pico', 'catalogComponentId': 7},
    {'componentName': 'Arduino Uno compatible board', 'marketplaceListingId': 'listing-123'},
    {'componentName': 'Unrelated motor', 'catalogComponentId': 99},
  ];
}

class FakeCountedProjects extends FakeProjects {
  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1, String query = '',
    int? categoryId, String? type}) async => HardwareProjectPage(
      items: [sample], hasMore: !mine,
      categoryCounts: mine ? {1: 2} : {1: 24},
    );
}

class _ControlledProjects extends FakeProjects {
  int requests = 0;
  Completer<HardwareProjectPage>? pending;
  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1,
      String query = '', int? categoryId, String? type}) {
    requests++;
    return pending?.future ?? super.page(mine: mine, page: page,
      query: query, categoryId: categoryId, type: type);
  }
}

class _GalleryProjects extends FakeProjects {
  @override
  Future<Map<String, dynamic>> publicRequest(String path) async => path.endsWith('/images') ? {
    'items': [
      {'id': 'first', 'isCover': true},
      {'id': 'second', 'isCover': false},
    ],
  } : {'items': [], 'videos': [], 'resources': []};
}

class _CollaboratorProjects extends FakeProjects {
  static const shared = HardwareProject(id: 'shared', title: 'Shared robot', type: 'PERSONAL',
    category: category, ownerName: 'Owner', status: 'APPROVED', canManage: false,
    members: [ProjectTeamMember(id: 'member', name: 'Co-author')]);

  @override
  Future<HardwareProjectPage> page({bool mine = false, int page = 1, String query = '',
    int? categoryId, String? type}) async =>
      const HardwareProjectPage(items: [shared], hasMore: false);
}

void main() {
  testWidgets('profile navigation opens My projects on first visit and on retained workspace',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = FakeProjects();
      Widget app(int mineVersion, int exploreVersion) => MaterialApp(home: Scaffold(
        body: HardwareProjectsScreen(repository: repo, mineVersion: mineVersion,
          exploreVersion: exploreVersion),
      ));
      await tester.pumpWidget(app(1, 0));
      await tester.pumpAndSettle();
      expect(repo.lastMine, isTrue);
      expect(find.text('Your projects'), findsOneWidget);
      expect(find.text('Arduino robot'), findsNothing);
      await tester.pumpWidget(app(1, 1));
      await tester.pumpAndSettle();
      expect(repo.lastMine, isFalse);
      expect(find.text('Arduino robot'), findsOneWidget);
      await tester.pumpWidget(app(2, 1));
      await tester.pumpAndSettle();
      expect(repo.lastMine, isTrue);
      expect(find.text('Your projects'), findsOneWidget);
      expect(find.text('Arduino robot'), findsNothing);
      expect(tester.takeException(), isNull);
    });

  testWidgets('accepted collaborators can preview but not manage another owner project', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    bool? openedAsOwner;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(
      repository: _CollaboratorProjects(), onPreview: (_, mine) => openedAsOwner = mine,
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    expect(find.text('Shared robot'), findsOneWidget);
    expect(find.byTooltip('Manage project'), findsNothing);
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(openedAsOwner, isFalse);
  });

  testWidgets('project gallery uses a wide photo frame and switches without resizing', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: 560, child: ProjectOverviewSections(
        repository: _GalleryProjects(), projectId: sample.id, mine: false, section: 'images')),
    ))));
    await tester.pumpAndSettle();
    final frame = find.byWidgetPredicate((widget) =>
      widget is AspectRatio && widget.aspectRatio == 16 / 9);
    expect(frame, findsOneWidget);
    final size = tester.getSize(frame);
    expect(size.width / size.height, closeTo(16 / 9, .001));
    expect(find.text('1 / 2 photos'), findsOneWidget);
    await tester.tap(find.byTooltip('Next image'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2 photos'), findsOneWidget);
    expect(tester.getSize(frame), size);
    expect(tester.takeException(), isNull);
  });

  testWidgets('project preview delegates to the workspace and keeps browse state', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = FakeProjects();
    HardwareProject? opened;
    bool? mine;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(
      repository: repository, onPreview: (project, owned) {
        opened = project;
        mine = owned;
      },
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(opened?.id, sample.id);
    expect(mine, isFalse);
    expect(find.text('Explore projects'), findsOneWidget);
    expect(find.text('Back to projects'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('embedded project details share the product layout and return within the shell', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var backs = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Row(children: [
      const SizedBox(width: 220, child: Text('Workspace navigation')),
      Expanded(child: HardwareProjectOverview(repository: _GalleryProjects(),
        project: sample, mine: false, onBack: () => backs++)),
    ]))));
    await tester.pumpAndSettle();
    expect(find.text('Workspace navigation'), findsOneWidget);
    expect(find.byType(EngiDetailsBreadcrumb), findsOneWidget);
    expect(find.byType(EngiDetailsPair), findsNWidgets(3));
    final pairs = tester.widgetList<EngiDetailsPair>(find.byType(EngiDetailsPair)).toList();
    expect(pairs.map((pair) => pair.leftFlex), [5, 6, 6]);
    expect(pairs.map((pair) => pair.rightFlex), [6, 4, 4]);
    // The gallery and introduction use natural heights to avoid intrinsic
    // layout work and unnecessary empty space in the shorter panel.
    expect(pairs.first.equalHeight, isFalse);
    expect(pairs.first.wide, isTrue);
    final topPair = find.byType(EngiDetailsPair).first;
    final panels = find.descendant(of: topPair, matching: find.byType(EngiDetailsPanel));
    expect(panels, findsNWidgets(2));
    final left = tester.getRect(panels.first);
    final right = tester.getRect(panels.last);
    expect(left.top, closeTo(right.top, .01));
    expect(right.left - left.right, closeTo(20, .01));
    expect(left.width / right.width, closeTo(5 / 6, .01));
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('Arduino robot'), findsOneWidget);
    await tester.tap(find.text('Back to projects'));
    expect(backs, 1);
    expect(tester.takeException(), isNull);
  });


  testWidgets('project tabs reuse fresh results and refresh keeps existing cards', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _ControlledProjects();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    expect(repo.requests, 1);
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    expect(repo.requests, 2);
    expect(find.text('Arduino robot'), findsNothing);
    await tester.tap(find.text('Explore projects'));
    await tester.pumpAndSettle();
    expect(repo.requests, 2);
    expect(find.text('Arduino robot'), findsOneWidget);
    repo.pending = Completer<HardwareProjectPage>();
    await tester.tap(find.byTooltip('Refresh projects'));
    await tester.pump();
    expect(find.text('Arduino robot'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    repo.pending!.complete(const HardwareProjectPage(items: [], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.text('Arduino robot'), findsNothing);
    expect(repo.requests, 3);
    expect(tester.takeException(), isNull);
  });


  testWidgets('project sidebar uses server totals rather than visible page length', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(
      repository: FakeCountedProjects()))));
    await tester.pumpAndSettle();
    final sidebar = find.byType(EngiBrowseSidebar);
    expect(find.descendant(of: sidebar, matching: find.text('24')), findsNWidgets(2));
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: sidebar, matching: find.text('2')), findsNWidgets(2));
    expect(find.descendant(of: sidebar, matching: find.text('24')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('marketplace and project cards share geometry and footer actions', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(
      repository: FakeProjects()))));
    await tester.pumpAndSettle();
    final projectCard = find.byType(EngiBrowseCard);
    expect(projectCard, findsOneWidget);
    final projectSize = tester.getSize(projectCard);
    expect(find.descendant(of: projectCard, matching: find.text('Details')), findsOneWidget);
    expect(find.byType(EngiBrowseSidebar), findsOneWidget);
    expect(tester.getSize(find.byType(EngiBrowseSidebar)).width, 240);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(
      width: projectSize.width, height: projectSize.height,
      child: EngiProductCard(name: 'Arduino Uno', category: 'Embedded Systems',
        supplier: 'Student', price: 50, imageUrl: null, onDetails: () {},
        marketplace: true, reserveTitleSpace: true),
    )))));
    await tester.pumpAndSettle();
    final productCard = find.byType(EngiBrowseCard);
    expect(productCard, findsOneWidget);
    expect(tester.getSize(productCard), projectSize);
    expect(find.descendant(of: productCard, matching: find.text('Details')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('moderation status chips show meaningful labels and distinct icons', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [
      AdminProjectStatusChip(status: 'PENDING'),
      AdminProjectStatusChip(status: 'APPROVED'),
      AdminProjectStatusChip(status: 'REJECTED'),
    ]))));
    expect(find.text('Pending review'), findsOneWidget);
    expect(find.text('Published'), findsOneWidget);
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('project browse uses singular count and keeps management off public cards', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
      HardwareProjectsScreen(repository: FakeProjects()))));
    await tester.pumpAndSettle();
    expect(find.text('1 project shown'), findsOneWidget);
    expect(find.text('Arduino robot'), findsOneWidget);
    expect(find.byTooltip('Manage project'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('private cover paths require the owner project and never resolve publicly', () {
    const id = '12345678-1234-1234-1234-123456789abc';
    const media = 'abcdef12-1234-1234-1234-123456789abc';
    const privatePath = '/projects/$id/private-images/$media';
    const owned = HardwareProject(id: id, title: 'CNC', type: 'PERSONAL',
      category: category, ownerName: 'Student', status: 'DRAFT', coverImageUrl: privatePath);
    const public = HardwareProject(id: id, title: 'CNC', type: 'PERSONAL',
      category: category, ownerName: 'Student', coverImageUrl: privatePath);
    expect(privateProjectCoverPath(owned), privatePath);
    expect(privateProjectCoverPath(public), isNull);
    expect(const HardwareProjectsRepository().coverUrl(owned), isNull);
  });

  testWidgets('only My projects shows management and removal requires confirmation', (tester) async {
    final repo = FakeManagedProjects();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Manage project'), findsNothing);
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    final menu = find.byTooltip('Manage project');
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove project'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.archived, isFalse);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove project'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove project'));
    await tester.pumpAndSettle();
    expect(repo.archivedRevision, 4);
    expect(find.text('Owned CNC'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved project cards persist and can be removed from the saved tab', (tester) async {
    final repo = FakeSavedProjects();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(
      repository: repo, enableSaved: true))));
    await tester.pumpAndSettle();
    final save = find.byTooltip('Save project');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.bookmarks, {sample.id});
    expect(find.byTooltip('Remove saved project'), findsOneWidget);
    final tab = find.text('Saved projects').first;
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await tester.pumpAndSettle();
    expect(find.text('Arduino robot'), findsOneWidget);
    final remove = find.byTooltip('Remove saved project');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(repo.bookmarks, isEmpty);
    expect(find.text('No saved projects yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('project YouTube embeds accept only canonical video links', () {
    expect(projectYouTubeEmbedUrl('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
      'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ');
    expect(projectYouTubeEmbedUrl('https://example.org/watch?v=dQw4w9WgXcQ'), isNull);
    expect(projectYouTubeEmbedUrl('https://www.youtube.com/watch?v=bad'), isNull);
    expect(projectYouTubeEmbedUrl('https://user@www.youtube.com/watch?v=dQw4w9WgXcQ'), isNull);
    expect(projectYouTubeEmbedUrl('https://www.youtube.com:8443/watch?v=dQw4w9WgXcQ'), isNull);
  });

  test('public video playback cannot resolve private or another project media paths', () {
    const project = '12345678-1234-1234-1234-123456789abc';
    const media = 'abcdef12-1234-1234-1234-123456789abc';
    expect(projectPublicMediaUrl(project, '/projects/$project/videos/$media', 'videos'), isNotNull);
    expect(projectPublicMediaUrl(project, '/projects/$project/private-videos/$media', 'videos'), isNull);
    expect(projectPublicMediaUrl(project, '/projects/$media/videos/$media', 'videos'), isNull);
    expect(projectPublicMediaUrl(project, 'https://example.org/video.mp4', 'videos'), isNull);
  });

  test('project finder ranks stored links first and omits unrelated products', () async {
    final products = await FakeProjectParts().availableParts();
    final matches = projectPartMatches(
      {'componentName': 'Arduino Uno', 'catalogComponentId': 42}, products);
    expect(matches.map(projectPartProductId), ['42', 'listing:listing-123']);
    final custom = projectPartMatches({'componentName': 'Raspberry Pi'}, products);
    expect(custom.map(projectPartProductId), ['7']);
    expect(projectPartMatches({'componentName': 'Unknown part'}, products), isEmpty);
  });

  testWidgets('project parts use one finder button and return the selected product', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: ProjectOverviewSections(repository: FakeProjectParts(), projectId: 'p',
        mine: true, section: 'components', onOpenProduct: (id, name) => selected = id),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Find components in Marketplace'), findsOneWidget);
    expect(find.text('2 component types · 3 units'), findsOneWidget);
    expect(find.text('×2'), findsOneWidget);
    expect(find.textContaining('View product'), findsNothing);
    await tester.tap(find.text('Arduino Uno'));
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await tester.tap(find.text('Find components in Marketplace'));
    await tester.pumpAndSettle();
    expect(find.text('Find project components'), findsOneWidget);
    expect(find.text('Search results (1)'), findsOneWidget);
    expect(find.textContaining('Name matches are not verified replacements'), findsOneWidget);
    await tester.tap(find.text('Arduino Uno ×2'));
    await tester.pumpAndSettle();
    expect(find.text('Search results (2)'), findsOneWidget);
    expect(find.textContaining('Name matches are not verified replacements'), findsNothing);
    await tester.tap(find.text('Raspberry Pi ×1'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Raspberry Pi Pico'));
    await tester.tap(find.text('Raspberry Pi Pico'));
    await tester.pumpAndSettle();
    expect(selected, '7');
    expect(tester.takeException(), isNull);
  });

  test('project parts navigate using the existing marketplace product IDs', () {
    expect(projectPartProductId({'catalogComponentId': 42}), '42');
    expect(projectPartProductId({'marketplaceListingId': 'listing-123'}), 'listing:listing-123');
    expect(projectPartProductId({'componentName': 'Custom motor'}), isNull);
    expect(projectPartProductId({'catalogComponentId': 42, 'marketplaceListingId': 'listing-123'}), isNull);
  });

  testWidgets('wide heading fills its slot and action is separate', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width: 760, child: HardwareProjectsHero(onCreate: () {})),
    ))));
    await tester.pumpAndSettle();
    final heading = tester.getRect(find.byType(HardwareProjectsHero));
    final title = tester.getRect(find.text('Hardware Projects'));
    final action = tester.getRect(find.text('Publish a project'));
    expect(heading.width, 760);
    expect(action.left, greaterThan(title.right));
    expect(action.right, lessThanOrEqualTo(heading.right));
    expect(tester.takeException(), isNull);
  });
  testWidgets('narrow heading places action below title', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width: 300, child: HardwareProjectsHero(onCreate: () {})),
    ))));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(HardwareProjectsHero)).width, 300);
    expect(tester.getRect(find.text('Publish a project')).top,
      greaterThan(tester.getRect(find.text('Hardware Projects')).bottom));
    expect(tester.takeException(), isNull);
  });
  test('parses typed project data from backend', () {
    final p = HardwareProject.fromJson({
      'id': 'p', 'title': 'Robot', 'type': 'COURSE', 'category': {'id': 1, 'name': 'Embedded Systems'},
      'owner': {'name': 'Student'}, 'estimatedBuildCostIls': '15.50', 'technologies': ['Arduino'],
    });
    expect(p.estimatedBuildCostIls, 15.5);
    expect(p.technologies, ['Arduino']);
    expect(hardwareProjectTypeLabel(p.type), 'Course project');
  });
  test('rejects non-API image URLs', () {
    const p = HardwareProject(id: 'p', title: 'Robot', type: 'COURSE', category: category,
      ownerName: 'Student', coverImageUrl: 'https://example.org/image.png');
    expect(const HardwareProjectsRepository().coverUrl(p), isNull);
  });
  testWidgets('shows real projects and switches to private projects', (tester) async {
    final repo = FakeProjects();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    expect(find.text('Hardware Projects'), findsOneWidget);
    expect(find.text('Arduino robot'), findsOneWidget);
    await tester.tap(find.text('My projects'));
    await tester.pumpAndSettle();
    expect(repo.lastMine, isTrue);
    expect(find.text('No projects yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('engineering field tiles filter and reset the live query', (tester) async {
    final repo = FakeProjects();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Categories & filters'));
    await tester.pumpAndSettle();
    final field = find.descendant(
      of: find.byType(EngiBrowseSidebar),
      matching: find.text('Embedded Systems'),
    );
    expect(field, findsOneWidget);
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(repo.lastCategory, 1);
    await tester.ensureVisible(find.text('Reset filters'));
    await tester.tap(find.text('Reset filters'));
    await tester.pumpAndSettle();
    expect(repo.lastCategory, isNull);
    expect(tester.takeException(), isNull);
  });
  testWidgets('projects use the shared workspace search and clear live filters', (tester) async {
    final repo = FakeProjects(empty: true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(
      repository: repo, displayName: 'Test Student'))));
    await tester.pumpAndSettle();
    expect(find.byType(EngiWorkspaceHeader), findsOneWidget);
    expect(find.text('Filter projects'), findsOneWidget);
    expect(find.text('Welcome, Test'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'CNC');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.lastQuery, 'CNC');
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(repo.lastQuery, '');
    expect(tester.takeException(), isNull);
  });
  testWidgets('search is debounced and empty response is honest', (tester) async {
    final repo = FakeProjects(empty: true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HardwareProjectsScreen(repository: repo))));
    await tester.pumpAndSettle();
    expect(find.text('No published projects yet'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'CNC');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.lastQuery, 'CNC');
    expect(find.text('No matching projects'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
