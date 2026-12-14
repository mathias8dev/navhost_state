import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:navhost/navhost.dart';
import 'package:navhost_state/navhost_state.dart';

import 'helpers.dart';

void main() {
  group('Obs widget', () {
    testWidgets('rebuilds when Rx value changes', (tester) async {
      final count = 0.obs;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() => Text('${count.value}', textDirection: TextDirection.ltr)),
      ));
      expect(find.text('0'), findsOneWidget);

      count.value = 1;
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('does not rebuild when unrelated Rx changes', (tester) async {
      final count = 0.obs;
      final unrelated = 0.obs;
      var buildCount = 0;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() {
          buildCount++;
          return Text('${count.value}', textDirection: TextDirection.ltr);
        }),
      ));
      expect(buildCount, 1);

      unrelated.value = 99;
      await tester.pump();
      expect(buildCount, 1);
    });

    testWidgets('re-tracks dependencies on conditional reads', (tester) async {
      final show = true.obs;
      final count = 0.obs;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() => Text(
              show.value ? 'count:${count.value}' : 'hidden',
              textDirection: TextDirection.ltr,
            )),
      ));
      expect(find.text('count:0'), findsOneWidget);

      count.value = 5;
      await tester.pump();
      expect(find.text('count:5'), findsOneWidget);

      show.value = false;
      await tester.pump();
      expect(find.text('hidden'), findsOneWidget);

      var buildAfterHide = 0;
      await tester.pumpWidget(stateTestApp(
        home: Obs(() {
          buildAfterHide++;
          return Text(
            show.value ? 'count:${count.value}' : 'hidden',
            textDirection: TextDirection.ltr,
          );
        }),
      ));
      buildAfterHide = 0;

      count.value = 10;
      await tester.pump();
      expect(buildAfterHide, 0);
    });

    testWidgets('nested Obs track independently', (tester) async {
      final outer = 'A'.obs;
      final inner = 'X'.obs;
      var outerBuilds = 0;
      var innerBuilds = 0;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() {
          outerBuilds++;
          return Column(children: [
            Text('outer:${outer.value}'),
            Obs(() {
              innerBuilds++;
              return Text('inner:${inner.value}');
            }),
          ]);
        }),
      ));
      expect(outerBuilds, 1);
      expect(innerBuilds, 1);

      inner.value = 'Y';
      await tester.pump();
      expect(outerBuilds, 1);
      expect(innerBuilds, 2);

      outer.value = 'B';
      await tester.pump();
      expect(outerBuilds, 2);
    });

    testWidgets('same value assignment does not rebuild', (tester) async {
      final count = 0.obs;
      var builds = 0;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() {
          builds++;
          return Text('${count.value}');
        }),
      ));
      expect(builds, 1);

      count.value = 0;
      await tester.pump();
      expect(builds, 1);
    });

    testWidgets('multiple Obs watching the same Rx all rebuild', (tester) async {
      final count = 0.obs;
      var buildsA = 0;
      var buildsB = 0;

      await tester.pumpWidget(stateTestApp(
        home: Column(children: [
          Obs(() {
            buildsA++;
            return Text('A:${count.value}');
          }),
          Obs(() {
            buildsB++;
            return Text('B:${count.value}');
          }),
        ]),
      ));
      expect(buildsA, 1);
      expect(buildsB, 1);

      count.value = 7;
      await tester.pump();
      expect(buildsA, 2);
      expect(buildsB, 2);
      expect(find.text('A:7'), findsOneWidget);
      expect(find.text('B:7'), findsOneWidget);
    });

    testWidgets('removed Obs stops listening', (tester) async {
      final show = true.obs;
      final count = 0.obs;
      var innerBuilds = 0;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() => show.value
            ? Obs(() {
                innerBuilds++;
                return Text('count:${count.value}');
              })
            : const Text('gone')),
      ));
      expect(innerBuilds, 1);

      show.value = false;
      await tester.pump();
      expect(find.text('gone'), findsOneWidget);
      innerBuilds = 0;

      count.value = 42;
      await tester.pump();
      expect(innerBuilds, 0);
    });

    testWidgets('rapid successive changes apply correctly', (tester) async {
      final count = 0.obs;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() => Text('${count.value}')),
      ));
      expect(find.text('0'), findsOneWidget);

      count.value = 1;
      count.value = 2;
      count.value = 3;
      await tester.pump();
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('Obs reading multiple Rx values rebuilds on any change',
        (tester) async {
      final first = 'A'.obs;
      final second = 'B'.obs;
      var builds = 0;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() {
          builds++;
          return Text('${first.value}-${second.value}');
        }),
      ));
      expect(builds, 1);
      expect(find.text('A-B'), findsOneWidget);

      first.value = 'X';
      await tester.pump();
      expect(builds, 2);
      expect(find.text('X-B'), findsOneWidget);

      second.value = 'Y';
      await tester.pump();
      expect(builds, 3);
      expect(find.text('X-Y'), findsOneWidget);
    });

    testWidgets('Rx with nullable type', (tester) async {
      final name = Rx<String?>(null);

      await tester.pumpWidget(stateTestApp(
        home: Obs(() => Text(name.value ?? 'none')),
      ));
      expect(find.text('none'), findsOneWidget);

      name.value = 'Alice';
      await tester.pump();
      expect(find.text('Alice'), findsOneWidget);

      name.value = null;
      await tester.pump();
      expect(find.text('none'), findsOneWidget);
    });

    testWidgets('global Rx shared across multiple routes', (tester) async {
      final shared = 0.obs;

      final nav = NavController(
        initialRoute: '/',
        routes: [
          NavRoute('/', (p, q) => Obs(() => Text('home:${shared.value}'))),
          NavRoute('/other', (p, q) => Obs(() => Text('other:${shared.value}'))),
        ],
      );

      await tester.pumpWidget(stateTestApp(home: NavHost(navController: nav)));
      await tester.pumpAndSettle();
      expect(find.text('home:0'), findsOneWidget);

      shared.value = 5;
      await tester.pump();
      expect(find.text('home:5'), findsOneWidget);

      nav.navigate('/other');
      await tester.pumpAndSettle();
      expect(find.text('other:5'), findsOneWidget);

      shared.value = 10;
      await tester.pump();
      expect(find.text('other:10'), findsOneWidget);
    });
  });

  group('ObsBuilder widget', () {
    testWidgets('rebuilds when Rx value changes', (tester) async {
      final count = 0.obs;

      await tester.pumpWidget(stateTestApp(
        home: ObsBuilder(builder: (context) => Text('${count.value}')),
      ));
      expect(find.text('0'), findsOneWidget);

      count.value = 1;
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('does not rebuild when unrelated Rx changes', (tester) async {
      final count = 0.obs;
      final unrelated = 0.obs;
      var buildCount = 0;

      await tester.pumpWidget(stateTestApp(
        home: ObsBuilder(builder: (context) {
          buildCount++;
          return Text('${count.value}');
        }),
      ));
      expect(buildCount, 1);

      unrelated.value = 99;
      await tester.pump();
      expect(buildCount, 1);
    });

    testWidgets('BuildContext inherits the surrounding text style', (tester) async {
      final label = 'hello'.obs;
      const style = TextStyle(fontSize: 24);

      await tester.pumpWidget(stateTestApp(
        home: DefaultTextStyle(
          style: style,
          child: ObsBuilder(
            builder: (context) => Text(
              label.value,
              style: DefaultTextStyle.of(context).style,
            ),
          ),
        ),
      ));
      expect(tester.widget<Text>(find.text('hello')).style, style);

      label.value = 'world';
      await tester.pump();
      expect(tester.widget<Text>(find.text('world')).style, style);
    });

    testWidgets('same value assignment does not rebuild', (tester) async {
      final count = 0.obs;
      var builds = 0;

      await tester.pumpWidget(stateTestApp(
        home: ObsBuilder(builder: (context) {
          builds++;
          return Text('${count.value}');
        }),
      ));
      expect(builds, 1);

      count.value = 0;
      await tester.pump();
      expect(builds, 1);
    });

    testWidgets('removed ObsBuilder stops listening', (tester) async {
      final show = true.obs;
      final count = 0.obs;
      var innerBuilds = 0;

      await tester.pumpWidget(stateTestApp(
        home: Obs(() => show.value
            ? ObsBuilder(builder: (context) {
                innerBuilds++;
                return Text('count:${count.value}');
              })
            : const Text('gone')),
      ));
      expect(innerBuilds, 1);

      show.value = false;
      await tester.pump();
      expect(find.text('gone'), findsOneWidget);
      innerBuilds = 0;

      count.value = 42;
      await tester.pump();
      expect(innerBuilds, 0);
    });
  });
}
