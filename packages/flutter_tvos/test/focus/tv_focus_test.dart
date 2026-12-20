// Copyright 2026 The FlutterTV Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tvos/flutter_tvos.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // Every case runs as iOS, which is what tvOS reports itself as -- patch 01
  // makes Platform.isIOS true there so defaultTargetPlatform resolves at all --
  // and iOS is precisely the platform the Focus widget declines to register
  // onFocus on. Under the binding's default of android the framework registers
  // a handler of its own and every assert below passes with TvFocus removed
  // entirely, which is how this was caught.
  final TargetPlatformVariant tvos =
      TargetPlatformVariant.only(TargetPlatform.iOS);

  /// Sends what the engine sends when the tvOS focus engine lands native focus
  /// on this node. Resolved through [WidgetTester.getSemantics] so that it names
  /// the same node the asserts do: a label finder matches the inner node the
  /// merge folded upward, which supports no actions at all.
  void sendFocusTo(WidgetTester tester, Finder finder) {
    final SemanticsNode node = tester.getSemantics(finder);
    node.owner!.performAction(node.id, SemanticsAction.focus);
  }

  testWidgets('the focus action is registered on the node that carries the tap',
      (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TvFocus(
            child: ElevatedButton(onPressed: () {}, child: const Text('One')),
          ),
        ),
      ),
    );

    // The focus engine only considers nodes carrying a tap, and the engine
    // dispatches the action to that node's id -- so a handler on an ancestor
    // node would never be reached.
    final SemanticsData data =
        tester.getSemantics(find.text('One')).getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(data.hasAction(SemanticsAction.focus), isTrue);
    handle.dispose();
  }, variant: tvos);

  testWidgets('the focus action moves Flutter focus to the wrapped widget',
      (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final FocusNode other = FocusNode(debugLabel: 'other');
    addTearDown(other.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              TvFocus(
                child:
                    ElevatedButton(onPressed: () {}, child: const Text('One')),
              ),
              ElevatedButton(
                focusNode: other,
                onPressed: () {},
                child: const Text('Two'),
              ),
            ],
          ),
        ),
      ),
    );

    other.requestFocus();
    await tester.pump();
    expect(other.hasPrimaryFocus, isTrue);

    sendFocusTo(tester, find.text('One'));
    await tester.pump();

    // What the viewer is being read and what Select activates are now the same
    // widget, which is the whole point.
    expect(other.hasPrimaryFocus, isFalse);
    expect(
      Focus.of(tester.element(find.text('One')), scopeOk: true).hasFocus,
      isTrue,
    );
    handle.dispose();
  }, variant: tvos);

  testWidgets('an explicit node is focused even when it is not in the child',
      (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final FocusNode elsewhere = FocusNode(debugLabel: 'elsewhere');
    addTearDown(elsewhere.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              // The node given to TvFocus belongs to the *other* button, which
              // is the only shape that tells the two code paths apart: anything
              // inside the child is also what the descendant fallback would
              // find, so focusing it proves nothing about precedence.
              TvFocus(
                focusNode: elsewhere,
                child:
                    ElevatedButton(onPressed: () {}, child: const Text('One')),
              ),
              ElevatedButton(
                focusNode: elsewhere,
                onPressed: () {},
                child: const Text('Two'),
              ),
            ],
          ),
        ),
      ),
    );

    expect(elsewhere.hasPrimaryFocus, isFalse);
    sendFocusTo(tester, find.text('One'));
    await tester.pump();
    expect(elsewhere.hasPrimaryFocus, isTrue);
    handle.dispose();
  }, variant: tvos);
}
