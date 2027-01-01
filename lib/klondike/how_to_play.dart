import 'settings.dart';

/// The rules of Klondike as [s] sets them.
Map<String, List<String>> klondikeRules(KlondikeSettings s) => {
  'Goal': [
    'Move all 52 cards to the four foundations at the top. Each foundation '
        'holds one suit, built up from ace to king.',
  ],
  'The table': [
    'There are seven columns. Only the last card in each starts face up. The '
        'rest of the cards are in the stock, the face-down pile in the top '
        'corner.',
  ],
  'Moving cards': [
    'In the columns, build down in alternating suit colors. For example, a 6 '
        'of clubs can go on a 7 of hearts or a 7 of diamonds.',
    'You can move several face-up cards together when they are already in '
        'order.',
    'When you move the last face-up card off a face-down one, the face-down '
        'card turns over.',
    s.anyCardOnEmpty
        ? 'Any card can go in an empty column.'
        : 'Only a king, or a run that starts with a king, can go in an empty '
              'column.',
    'You can drag the top card of a foundation back to a column if you need '
        'it.',
  ],
  'Using the stock': [
    s.drawCount == 1
        ? 'Tap the stock to turn over one card. You can play that card on a '
              'column or a foundation.'
        : 'Tap the stock to turn over three cards. You can only play the top '
              'one, which then frees the card under it.',
    switch (s.maxPasses) {
      0 =>
        'When the stock runs out, tap its empty space to go through it again, '
            'as often as you like.',
      1 => 'You can go through the stock only once.',
      final n =>
        'When the stock runs out, tap its empty space to go through it again. '
            'You can go through it $n times in total.',
    },
  ],
  'Controls': [
    'Tap a card to send it to the best place it can go, or drag it where you '
        'want it.',
    if (s.hints) 'Hint outlines a useful move.',
    if (s.undoLimit != 0)
      s.undoLimit == null
          ? 'Undo takes back your last move, as many times as you like.'
          : 'Undo takes back your last move, up to ${s.undoLimit} times a game.',
    'When every card is face up and the rest is routine, a Finish button '
        'appears.',
  ],
  'Good to know': [
    if (s.winnableDeals)
      'You have winnable deals on, so the app looks for a deal it has already '
          'solved.'
    else
      "Not every deal can be won. Turn on Winnable deals only in Settings if "
          "you'd like ones that can.",
    'Uncover face-down cards early, and try not to empty a column unless you '
        'have something to put there.',
  ],
};
