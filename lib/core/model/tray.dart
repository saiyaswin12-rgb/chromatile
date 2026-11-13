import '../config/game_config.dart';
import 'piece.dart';

/// One of the three tray positions, left to right. The Prism Piece is always
/// dealt into [right], the 3rd slot (BUILD_PLAN §2.4 step 11).
enum TraySlot { left, middle, right }

/// The immutable tray: [GameConfig.traySize] slots, each holding a [Piece] or
/// nothing (already placed).
final class Tray {
  /// A tray holding exactly [GameConfig.traySize] entries, in [TraySlot]
  /// order.
  factory Tray(List<Piece?> slots) {
    if (slots.length != GameConfig.traySize) {
      throw ArgumentError.value(
        slots.length,
        'slots.length',
        'must be ${GameConfig.traySize}',
      );
    }
    return Tray._(List<Piece?>.unmodifiable(slots));
  }

  /// A tray with all slots empty.
  factory Tray.empty() => _empty;

  factory Tray.fromJson(Map<String, Object?> json) => Tray([
    for (final slot in json['slots']! as List<Object?>)
      slot == null ? null : Piece.fromJson(slot as Map<String, Object?>),
  ]);

  Tray._(this.slots);

  static final Tray _empty = Tray._(
    List<Piece?>.unmodifiable(List<Piece?>.filled(GameConfig.traySize, null)),
  );

  /// The pieces by slot, left to right; null means the slot is empty.
  final List<Piece?> slots;

  Piece? operator [](TraySlot slot) => slots[slot.index];

  /// Copy with [slot] set to [piece] (null empties it).
  Tray withSlot(TraySlot slot, Piece? piece) {
    final next = List<Piece?>.of(slots)..[slot.index] = piece;
    return Tray._(List<Piece?>.unmodifiable(next));
  }

  /// Copy with [slot] emptied (the piece was placed).
  Tray without(TraySlot slot) => withSlot(slot, null);

  /// True when every slot is empty (time to deal, §2.4 step 11).
  bool get isEmpty => slots.every((piece) => piece == null);

  /// The slots that still hold a piece, left to right.
  List<TraySlot> get occupiedSlots => [
    for (final slot in TraySlot.values)
      if (slots[slot.index] != null) slot,
  ];

  /// The remaining pieces, left to right.
  List<Piece> get pieces => slots.whereType<Piece>().toList();

  Map<String, Object?> toJson() => {
    'slots': [for (final piece in slots) piece?.toJson()],
  };

  @override
  bool operator ==(Object other) {
    if (other is! Tray) return false;
    for (var i = 0; i < slots.length; i++) {
      if (slots[i] != other.slots[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(slots);

  @override
  String toString() => 'Tray(${slots.join(', ')})';
}
