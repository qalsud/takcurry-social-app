enum EventCategory {
  food,
  drinks,
  sports,
  music,
  other,
}

extension EventCategoryX on EventCategory {
  String get label {
    switch (this) {
      case EventCategory.food:
        return 'Food';
      case EventCategory.drinks:
        return 'Drinks';
      case EventCategory.sports:
        return 'Sports';
      case EventCategory.music:
        return 'Music';
      case EventCategory.other:
        return 'Other';
    }
  }

  double get gmapsHue {
    switch (this) {
      case EventCategory.food:
        return 30.0;
      case EventCategory.drinks:
        return 270.0;
      case EventCategory.sports:
        return 120.0;
      case EventCategory.music:
        return 210.0;
      case EventCategory.other:
        return 0.0;
    }
  }
}
