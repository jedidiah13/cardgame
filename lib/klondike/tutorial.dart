import '../cards/playing_card.dart';
import 'game.dart';

/// One step of the guided game. Without a [move], the player just reads it.
class TutorialStep {
  const TutorialStep(this.text, [this.move]);
  final String text;
  final Move? move;
}

/// A prepared deal in which [tutorialSteps] can be played in order.
KlondikeGame tutorialGame() {
  final placed = {
    0: PlayingCard.of(Suit.hearts, 7),
    1: PlayingCard.of(Suit.spades, 1),
    2: PlayingCard.of(Suit.clubs, 6),
    3: PlayingCard.of(Suit.hearts, 4),
    4: PlayingCard.of(Suit.spades, 2),
    5: PlayingCard.of(Suit.hearts, 13),
    9: PlayingCard.of(Suit.spades, 8),
    14: PlayingCard.of(Suit.clubs, 3),
    20: PlayingCard.of(Suit.spades, 9),
    27: PlayingCard.of(Suit.clubs, 11),
    28: PlayingCard.of(Suit.diamonds, 5),
  };
  final rest = fullDeck().where((c) => !placed.containsValue(c)).iterator;
  PlayingCard next() => (rest..moveNext()).current;
  return KlondikeGame([
    for (var i = 0; i < 52; i++) placed[i] ?? next(),
  ], const KlondikeRules());
}

const tutorialSteps = [
  TutorialStep(
    'The goal is to move every card to the four spaces marked A, called the '
    'foundations. Each one takes a single suit, in order from ace to king.',
  ),
  TutorialStep(
    'In the columns, cards go in descending order and alternate suit colors. '
    'Move the 6 of clubs onto the 7 of hearts. Tap it or drag it.',
    Move(7, 6),
  ),
  TutorialStep(
    'That turned over the card underneath, and it is an ace. Aces start the '
    'foundations, so send the ace of spades up.',
    Move(7, 2),
  ),
  TutorialStep(
    'Now you have an empty column. Only a king can go there, so move the king '
    'of hearts into it.',
    Move(8, 7),
  ),
  TutorialStep(
    'The 2 of spades turned over, and its ace is already up. Send the 2 to '
    'the foundation too.',
    Move(8, 2),
  ),
  TutorialStep(
    'Cards already in order can move together. Tap or drag the 7 of hearts to '
    'move it and the 6 of clubs onto the 8 of spades.',
    Move(6, 9, 2),
  ),
  TutorialStep(
    'When you need another card, use the stock, the face-down pile at the '
    'top. Tap it to turn over a card.',
    Move.draw,
  ),
  TutorialStep(
    'You can play the card you just turned over. Move the 5 of diamonds onto '
    'the 6 of clubs.',
    Move(waste, 9),
  ),
  TutorialStep(
    "That's how to play. When the stock runs out, tap its empty space to go "
    'through it again. Some settings turn over three cards at a time or limit '
    'how often you can do this.',
  ),
  TutorialStep(
    'If you get stuck in a real game, Hint outlines a useful move and Undo '
    'takes one back, unless your settings turn them off. Have fun!',
  ),
];
