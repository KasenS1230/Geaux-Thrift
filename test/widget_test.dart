import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lsupop/main.dart';
import 'package:lsupop/data/listing_repository.dart';
import 'package:lsupop/data/message_store.dart';
import 'package:lsupop/models/listing_filters.dart';
import 'package:lsupop/widgets/listing_card.dart';
import 'package:lsupop/widgets/listing_photo.dart';

Map<String, dynamic> listing(String title) => {
  'id': title,
  'title': title,
  'priceCents': 825,
  'sellerName': 'Demo Seller',
  'category': 'Dorm',
  'condition': 'Good',
  'description': '',
};
http.Response page(List<Map<String, dynamic>> items) =>
    http.Response(jsonEncode({'listings': items}), 200);
http.Response categoryPage(List<String> names) =>
    http.Response(jsonEncode({'categories': names}), 200);
ListingRepository repository(
    Future<http.Response> Function(http.Request) handler, {
      List<String> categories = fallbackCategories,
    }) => ListingRepository(
  // Browse and the sell form both load the category list when they open, so
  // serve it here and let each test describe only the requests it cares about.
  // A test that wants to drive /categories itself handles it in its handler
  // and reaches this only for what it leaves unhandled.
  client: MockClient((request) async {
    if (request.url.path == '/categories' && request.method == 'GET') {
      return categoryPage(categories);
    }
    return handler(request);
  }),
  baseUrl: 'http://localhost:3000',
);

/// An already-loaded store over memory.
///
/// HomeScreen keeps the Messages tab mounted inside its IndexedStack, so a
/// store still loading leaves a spinner on screen and pumpAndSettle never
/// settles. Injecting one skips the real shared_preferences plugin, which
/// never answers under flutter_test.
MessageStore messageStore() {
  final store = MessageStore(storage: InMemoryMessageStorage());
  unawaited(store.load());
  return store;
}

void main() {
  test('money is parsed exactly and invalid prices are rejected', () {
    expect(parsePriceCents('8.25'), 825);
    expect(parsePriceCents('0.01'), 1);
    expect(parsePriceCents(' 8.2 '), 820);
    expect(parsePriceCents('1000000'), 100000000);
    for (final text in [
      '-1',
      'NaN',
      'Infinity',
      '1e3',
      '2.345',
      '',
      '1000000.01',
    ]) {
      expect(parsePriceCents(text), isNull, reason: text);
    }
  });
  test('repository sends encoded filters and converts API cents', () async {
    final repo = repository((request) async {
      expect(request.url.queryParameters, {
        'q': 'mug & cup',
        'category': 'Dorm',
        'minPriceCents': '100',
        'maxPriceCents': '1000',
        'limit': '50',
        'offset': '50',
      });
      return page([listing('Mug')]);
    });
    final items = await repo.fetch(
      query: 'mug & cup',
      category: 'Dorm',
      minPriceCents: 100,
      maxPriceCents: 1000,
      offset: 50,
    );
    expect(items.single.price, 8.25);
    repo.close();
  });
  test(
    'create sends integer cents and no client-controlled identity',
        () async {
      final repo = repository((request) async {
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'title': 'Mug',
          'priceCents': 825,
          'category': 'Dorm',
          'description': '',
        });
        return http.Response(jsonEncode(listing('Mug')), 201);
      });
      expect(
        (await repo.create(
          title: ' Mug ',
          priceCents: 825,
          category: 'Dorm',
        )).id,
        'Mug',
      );
      repo.close();
    },
  );
  testWidgets('home shows server listings, bottom bar and sell button', (
      tester,
      ) async {
    final repo = repository((_) async => page([listing('Server Mug')]));
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Browse'), findsOneWidget);
    expect(find.byTooltip('Messages'), findsOneWidget);
    expect(find.byTooltip('Post an item'), findsOneWidget);
    expect(find.text('Server Mug'), findsOneWidget);
    expect(find.bySemanticsLabel('Geaux Thrift'), findsOneWidget);
  });
  testWidgets('bottom bar switches between browse and messages', (
      tester,
      ) async {
    final repo = repository((_) async => page([listing('Server Mug')]));
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    bool hasHint(String hint) => find
        .byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == hint,
    )
        .evaluate()
        .isNotEmpty;
    expect(hasHint('Search LSU merch'), isTrue);
    await tester.tap(find.byTooltip('Messages'));
    await tester.pumpAndSettle();
    expect(hasHint('Search messages'), isTrue);
    expect(find.text('Server Mug'), findsNothing);
    await tester.tap(find.byTooltip('Browse'));
    await tester.pumpAndSettle();
    expect(find.text('Server Mug'), findsOneWidget);
  });
  testWidgets('failed browse can retry successfully', (tester) async {
    var failed = true;
    final repo = repository(
          (_) async => failed ? http.Response('{}', 500) : page([]),
    );
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    failed = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No listings found'), findsOneWidget);
  });
  testWidgets('search and price controls send server filters', (tester) async {
    Uri? last;
    final repo = repository((request) async {
      last = request.url;
      return page([]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
            (widget) =>
        widget is TextField &&
            widget.decoration?.hintText == 'Search LSU merch',
      ),
      'mug',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(last!.queryParameters['q'], 'mug');
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Min price'),
      '5.25',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Max price'),
      '10',
    );
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();
    expect(last!.queryParameters['minPriceCents'], '525');
    expect(last!.queryParameters['maxPriceCents'], '1000');
    // The active range shows as a chip that clears the filter.
    expect(find.text('\$5.25 – \$10'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear price filter'));
    await tester.pumpAndSettle();
    expect(last!.queryParameters.containsKey('minPriceCents'), isFalse);
    expect(find.text('\$5.25 – \$10'), findsNothing);
  });
  testWidgets('filter sidebar rejects min above max and fills presets', (
      tester,
      ) async {
    final repo = repository((_) async => page([]));
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Min price'),
      '20',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Max price'),
      '10',
    );
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();
    expect(find.text('Less than min'), findsOneWidget);
    expect(find.text('Show results'), findsOneWidget); // still open
    await tester.tap(find.text('\$10 – \$25'));
    await tester.pumpAndSettle();
    expect(find.text('Less than min'), findsNothing);
    expect(find.widgetWithText(TextFormField, '10'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '25'), findsOneWidget);
  });
  testWidgets('late search responses cannot overwrite newer results', (
      tester,
      ) async {
    final old = Completer<http.Response>();
    final repo = repository((request) async {
      if (request.url.queryParameters['q'] == 'old') return old.future;
      return page([listing(request.url.queryParameters['q'] ?? 'Initial')]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byWidgetPredicate(
            (widget) =>
        widget is TextField &&
            widget.decoration?.hintText == 'Search LSU merch',
      ),
      'old',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(
      find.byWidgetPredicate(
            (widget) =>
        widget is TextField &&
            widget.decoration?.hintText == 'Search LSU merch',
      ),
      'new',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    old.complete(page([listing('Old response')]));
    await tester.pumpAndSettle();
    expect(find.text('new'), findsWidgets);
    expect(find.text('Old response'), findsNothing);
  });
  testWidgets(
    'posting waits for success, prevents duplicate submits and refreshes browse',
        (tester) async {
      final pending = Completer<http.Response>();
      var posts = 0;
      var saved = false;
      final repo = repository((request) async {
        if (request.method == 'POST') {
          posts++;
          return pending.future;
        }
        return page(saved ? [listing('New Mug')] : []);
      });
      addTearDown(repo.close);
      await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Post an item'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'What are you selling?'),
        'New Mug',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Price'),
        '8.25',
      );
      await tester.scrollUntilVisible(
        find.text('Post listing'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Post listing'));
      await tester.pump();
      expect(find.text('Saving…'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      saved = true;
      pending.complete(http.Response(jsonEncode(listing('New Mug')), 201));
      await tester.pumpAndSettle();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(posts, 1);
      expect(find.text('New Mug'), findsOneWidget);
      expect(find.text('Listing saved'), findsOneWidget);
    },
  );
  testWidgets('failed post preserves input and allows retry', (tester) async {
    final repo = repository(
          (request) async =>
      request.method == 'POST' ? http.Response('{}', 500) : page([]),
    );
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post an item'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'What are you selling?'),
      'Keep my draft',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Price'), '8');
    await tester.scrollUntilVisible(
      find.text('Post listing'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Post listing'));
    await tester.pumpAndSettle();
    expect(find.text('Keep my draft'), findsOneWidget);
    expect(find.textContaining('server could not complete'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });

  test('categories round-trip through the API', () async {
    final repo = repository((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/categories');
      // Whitespace is trimmed before it reaches the server.
      expect(jsonDecode(request.body), {'name': 'Vinyl'});
      return http.Response(jsonEncode({'name': 'Vinyl'}), 201);
    });
    expect(await repo.fetchCategories(), fallbackCategories);
    expect(await repo.createCategory('  Vinyl  '), 'Vinyl');
    repo.close();
  });
  test('reserved and oversized category names never reach the server', () async {
    final repo = repository((_) async => fail('should not send a request'));
    for (final name in ['', '   ', 'All', 'all', 'x' * 31]) {
      await expectLater(
        repo.createCategory(name),
        throwsA(isA<ListingApiException>()),
        reason: name,
      );
    }
    repo.close();
  });
  testWidgets('browse chips come from the server and filter by the new one', (
      tester,
      ) async {
    Uri? last;
    final repo = repository(
          (request) async {
        last = request.url;
        return page([listing('Record')]);
      },
      categories: ['Apparel', 'Vinyl'],
    );
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    // 'All' is the app's own chip; the rest are whatever the server reports.
    expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Vinyl'), findsOneWidget);
    // A built-in the server no longer lists is gone.
    expect(find.widgetWithText(ChoiceChip, 'Books'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Vinyl'));
    await tester.pumpAndSettle();
    expect(last!.queryParameters['category'], 'Vinyl');
  });
  testWidgets('browse falls back to built-in chips when categories fail', (
      tester,
      ) async {
    final repo = repository((request) async {
      if (request.url.path == '/categories') return http.Response('{}', 500);
      return page([listing('Mug')]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    // The listings still loaded, so the outage must not take the chips with it.
    expect(find.text('Mug'), findsOneWidget);
    for (final name in ['All', ...fallbackCategories]) {
      expect(find.widgetWithText(ChoiceChip, name), findsOneWidget, reason: name);
    }
  });
  testWidgets('a new category is created, selected and used for the listing', (
      tester,
      ) async {
    Map<String, dynamic>? posted;
    final repo = repository(
          (request) async {
        if (request.url.path == '/categories' && request.method == 'POST') {
          // The server owns the spelling: it answers with the stored casing.
          expect(jsonDecode(request.body), {'name': 'vinyl'});
          return http.Response(jsonEncode({'name': 'Vinyl'}), 201);
        }
        if (request.url.path == '/listings' && request.method == 'POST') {
          posted = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode(listing('Record')), 201);
        }
        return page([]);
      },
      categories: ['Apparel', 'Books'],
    );
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post an item'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'What are you selling?'),
      'Record',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Price'), '8.25');
    await tester.tap(find.widgetWithText(TextButton, 'Add new category'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Category name'),
      'vinyl',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    // The dialog closed and the stored spelling is now the selection.
    expect(find.widgetWithText(TextField, 'Category name'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text('Vinyl'),
      ),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('Post listing'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Post listing'));
    await tester.pumpAndSettle();
    expect(posted!['category'], 'Vinyl');
  });
  testWidgets('a rejected category name is reported without closing the dialog', (
      tester,
      ) async {
    final repo = repository((request) async {
      if (request.url.path == '/categories' && request.method == 'POST') {
        return http.Response('{}', 400);
      }
      return page([]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post an item'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Add new category'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Category name'),
      'Vinyl',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    expect(find.textContaining('would not accept'), findsOneWidget);
    // Still open, with the typed name intact, so the user can fix it.
    expect(find.widgetWithText(TextField, 'Category name'), findsOneWidget);
    expect(find.text('Vinyl'), findsOneWidget);
    // Cancelling leaves the original selection untouched.
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text(fallbackCategories.first),
      ),
      findsOneWidget,
    );
  });
  testWidgets('adding a listing to the cart shows it on the cart screen', (
      tester,
      ) async {
    final repo = repository((_) async => page([listing('Server Mug')]));
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(GridView), const Offset(0, -100));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Server Mug'));
    await tester.pumpAndSettle();
    expect(find.text('Add to Cart'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Cart'));
    await tester.pump();
    expect(find.text('Added to cart'), findsOneWidget);
    expect(find.text('Remove from Cart'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cart'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byTooltip('Cart'));
    await tester.pumpAndSettle();
    expect(find.text('Server Mug'), findsOneWidget);
    expect(find.text('\$8.25'), findsWidgets);
  });
  test('repository sends size, condition and sort filters', () async {
    final repo = repository((request) async {
      expect(request.url.queryParameters, {
        'size': 'S,M',
        'condition': 'Like new,Good',
        'sort': 'price_desc',
        'limit': '50',
        'offset': '0',
      });
      return page([listing('Tee')]);
    });
    await repo.fetch(
      sizes: ['S', 'M'],
      conditions: ['Like new', 'Good'],
      sort: ListingSort.priceHighToLow,
    );
    repo.close();
  });
  test('create sends size and condition when the seller picks them', () async {
    final repo = repository((request) async {
      expect(jsonDecode(request.body), {
        'title': 'Tee',
        'priceCents': 1500,
        'category': 'Apparel',
        'description': '',
        'size': 'M',
        'condition': 'Like new',
      });
      return http.Response(jsonEncode(listing('Tee')), 201);
    });
    await repo.create(
      title: 'Tee',
      priceCents: 1500,
      category: 'Apparel',
      size: 'M',
      condition: 'Like new',
    );
    repo.close();
  });
  testWidgets('the sort menu reorders results through the server', (
    tester,
  ) async {
    Uri? last;
    final repo = repository((request) async {
      last = request.url;
      return page([listing('Mug')]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    // Newest is the default, so it is not sent.
    expect(last!.queryParameters.containsKey('sort'), isFalse);
    expect(find.text('Newest'), findsOneWidget);
    await tester.tap(find.byTooltip('Sort listings'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<ListingSort>, 'Price: Low to High'),
    );
    await tester.pumpAndSettle();
    expect(last!.queryParameters['sort'], 'price_asc');
    expect(find.text('Price: Low to High'), findsOneWidget); // button label
    await tester.tap(find.byTooltip('Sort listings'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<ListingSort>, 'Price: High to Low'),
    );
    await tester.pumpAndSettle();
    expect(last!.queryParameters['sort'], 'price_desc');
  });
  testWidgets('size and condition filters apply together and can be removed', (
    tester,
  ) async {
    Uri? last;
    final repo = repository((request) async {
      last = request.url;
      return page([listing('Tee')]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    // Picked out of order on purpose: requests use the menu order.
    for (final label in ['M', 'S', 'Like new']) {
      final chip = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pump();
    }
    await tester.tap(find.text('Show results'));
    await tester.pumpAndSettle();
    expect(last!.queryParameters['size'], 'S,M');
    expect(last!.queryParameters['condition'], 'Like new');
    expect(find.text('Size S'), findsOneWidget);
    expect(find.text('Size M'), findsOneWidget);
    expect(find.text('Like new'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove size S'));
    await tester.pumpAndSettle();
    expect(last!.queryParameters['size'], 'M');
    expect(find.text('Size S'), findsNothing);
    await tester.tap(find.byTooltip('Remove Like new'));
    await tester.pumpAndSettle();
    expect(last!.queryParameters.containsKey('condition'), isFalse);
  });
  testWidgets('the sell form posts the chosen size and condition', (
    tester,
  ) async {
    Map<String, dynamic>? posted;
    final repo = repository((request) async {
      if (request.method == 'POST') {
        posted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(listing('Tee')), 201);
      }
      return page([]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post an item'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'What are you selling?'),
      'Tee',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Price'), '15');
    for (final label in ['Like new', 'L']) {
      final chip = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pump();
    }
    await tester.scrollUntilVisible(
      find.text('Post listing'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Post listing'));
    await tester.pumpAndSettle();
    expect(posted!['size'], 'L');
    expect(posted!['condition'], 'Like new');
  });
  testWidgets('a listing with no size picked posts no size', (tester) async {
    Map<String, dynamic>? posted;
    final repo = repository((request) async {
      if (request.method == 'POST') {
        posted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode(listing('Mug')), 201);
      }
      return page([]);
    });
    addTearDown(repo.close);
    await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Post an item'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'What are you selling?'),
      'Mug',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Price'), '8');
    await tester.scrollUntilVisible(
      find.text('Post listing'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Post listing'));
    await tester.pumpAndSettle();
    expect(posted!.containsKey('size'), isFalse);
    expect(posted!['condition'], 'Good');
  });
  for (final (name, size, columns) in [
    ('phone', const Size(390, 844), 2),
    ('tablet', const Size(1024, 768), 5),
    ('desktop', const Size(1600, 1000), 6),
  ]) {
    testWidgets(
      'browse grid on a $name has $columns columns of square photos',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repo = repository(
          (_) async => page([for (var i = 0; i < 12; i++) listing('Item $i')]),
        );
        addTearDown(repo.close);
        await tester.pumpWidget(LsuPopApp(repository: repo, messageStore: messageStore()));
        await tester.pumpAndSettle();
        final cards = find.byType(ListingCard);
        final firstRowTop = tester.getTopLeft(cards.first).dy;
        final inFirstRow = cards
            .evaluate()
            .where(
              (e) =>
                  tester.getTopLeft(find.byWidget(e.widget)).dy == firstRowTop,
            )
            .length;
        expect(inFirstRow, columns);
        // Photos are square at every width: cropped, never stretched.
        final photo = tester.getSize(find.byType(ListingPhoto).first);
        expect(photo.width, moreOrLessEquals(photo.height, epsilon: 0.01));
        // Content never sprawls past the max width on big screens.
        final gridWidth = tester.getSize(find.byType(GridView)).width;
        expect(gridWidth, lessThanOrEqualTo(1200));
      },
    );
  }
}
