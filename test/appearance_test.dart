import 'package:cardgame/cards/appearance.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return x > y ? x / y : y / x;
}

void main() {
  test('every suit color is readable on every card face', () {
    for (final face in FaceColor.values) {
      for (final suit in SuitColor.values) {
        expect(
          contrast(suit.on(face), face.color),
          greaterThan(4.5),
          reason: '$suit on $face',
        );
      }
    }
  });

  test('each suit color clashes with itself but leaves several choices', () {
    for (final face in FaceColor.values) {
      for (final suit in SuitColor.values) {
        expect(suit.clashesWith(suit, face), isTrue);
        final allowed = [
          for (final other in SuitColor.values)
            if (!suit.clashesWith(other, face)) other.name,
        ];
        printOnFailure('$suit on $face allows $allowed');
        expect(allowed.length, greaterThanOrEqualTo(2));
      }
    }
  });

  test('saved colors load, and a clashing save goes back to red and black', () {
    const look = Appearance(
      table: TableColor.purple,
      face: FaceColor.dark,
      redSuits: SuitColor.orange,
      blackSuits: SuitColor.blue,
    );
    expect(Appearance.fromJson(look.toJson()), look);
    final bad = Appearance.fromJson({
      'redSuits': 'blue',
      'blackSuits': 'blue',
      'table': 'nope',
    });
    expect(bad, const Appearance());
  });
}
