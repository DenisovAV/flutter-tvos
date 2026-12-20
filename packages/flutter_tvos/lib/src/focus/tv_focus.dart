// Copyright 2026 The FlutterTV Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart'
    show
        BuildContext,
        Focus,
        FocusNode,
        MergeSemantics,
        Semantics,
        State,
        StatefulWidget,
        Widget;

/// Lets Flutter's focus follow the tvOS focus cursor while a screen reader is
/// running.
///
/// Wrap a focusable widget in this and, with VoiceOver or Switch Control on,
/// Flutter focuses it when the platform's focus engine does. Without one, this
/// widget does nothing at all: the engine dispatches nothing, and the remote's
/// arrow keys go on moving Flutter's focus as they always have.
///
/// ## Why an app has to ask for this
///
/// Under VoiceOver on tvOS the cursor rides the platform's focus engine, not the
/// accessibility-focus callback a phone uses. The engine moves native focus to
/// the object the viewer is being read, and then — measured on an Apple TV 4K
/// running tvOS 27.2.1 — Flutter's own focus does not move at all. Select
/// arrives as a key, and a key activates whatever Flutter focused, so the viewer
/// hears one widget announced and activates another.
///
/// The engine half of the fix dispatches [SemanticsAction.focus] to the node
/// that took native focus. The framework routes that action to whatever handler
/// `SemanticsProperties.onFocus` registered on that node — and the [Focus]
/// widget registers one on every platform except `TargetPlatform.iOS`, which is
/// what tvOS reports itself as. So on this platform no handler exists unless a
/// widget puts one there, which is all this widget does.
///
/// It will stop being necessary if that exclusion is lifted upstream
/// (flutter/flutter#199058 and its follow-up). Until then an app that wants the
/// two to agree has to say where.
///
/// ## What it focuses
///
/// Pass [focusNode] when the wrapped widget already has one — that node is then
/// the one that takes focus, with no guessing:
///
/// ```dart
/// TvFocus(
///   focusNode: node,
///   child: ElevatedButton(focusNode: node, onPressed: play, child: Text('Play')),
/// )
/// ```
///
/// Leave it out and the first focusable descendant takes focus instead, which is
/// the common case because most widgets own their focus node privately:
///
/// ```dart
/// TvFocus(child: ElevatedButton(onPressed: play, child: Text('Play')))
/// ```
///
/// Wrap one focusable widget, not a group: with several inside, "the first
/// focusable descendant" is traversal order, which is rarely what the viewer was
/// being read.
///
/// ## What it costs
///
/// The child's semantics are merged into one node, because that is the only
/// placement where the handler lands on the node the engine names. For a button
/// that changes nothing — it already was one node. For a composite tile, an
/// image with a title and a subtitle, a screen reader will read the tile as a
/// single item instead of three, which on a TV is usually what is wanted but is
/// a change all the same. Pass [focusNode] and put [TvFocus] around the
/// focusable part alone if a subtree needs to keep its inner nodes.
///
/// ## Text fields
///
/// Do not expect this for a [TextField]. The engine never dispatches the action
/// to a text field's node, deliberately: `TextField` registers its own
/// `onFocus`, and that handler opens an editing session, so a cursor passing
/// over a search box would cost the viewer the screen to the system keyboard. A
/// field on a TV takes focus when the viewer clicks it.
class TvFocus extends StatefulWidget {
  /// Creates a wrapper that lets the tvOS focus cursor move Flutter's focus.
  const TvFocus({super.key, this.focusNode, required this.child});

  /// The node to focus when the platform asks.
  ///
  /// When null, the first focusable descendant is focused instead.
  final FocusNode? focusNode;

  /// The focusable widget whose focus should follow the cursor.
  final Widget child;

  @override
  State<TvFocus> createState() => _TvFocusState();
}

class _TvFocusState extends State<TvFocus> {
  /// Never focusable and never in traversal order: it is here to hold a place in
  /// the focus tree so that [FocusNode.traversalDescendants] can name the
  /// child's own nodes, not to take focus itself.
  late final FocusNode _probe = FocusNode(
    debugLabel: 'TvFocus',
    skipTraversal: true,
    canRequestFocus: false,
  );

  @override
  void dispose() {
    _probe.dispose();
    super.dispose();
  }

  void _takeFocus() {
    final FocusNode? explicit = widget.focusNode;
    if (explicit != null) {
      if (explicit.canRequestFocus) {
        explicit.requestFocus();
      }
      return;
    }
    for (final FocusNode node in _probe.traversalDescendants) {
      if (node.canRequestFocus) {
        node.requestFocus();
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // [MergeSemantics] is load-bearing, not decoration. The focus engine only
    // considers nodes carrying a tap, and the engine dispatches the action to
    // that node's id -- so the handler has to be on the child's own node. An
    // annotation above it, with `container` either way, lands on an ancestor
    // node that the engine never names. Measured: of five placements, only the
    // two wrapped in [MergeSemantics] put the action on the node carrying the
    // tap.
    return Focus(
      focusNode: _probe,
      child: MergeSemantics(
        child: Semantics(
          onFocus: _takeFocus,
          child: widget.child,
        ),
      ),
    );
  }
}
