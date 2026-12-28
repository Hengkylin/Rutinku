import 'package:flutter_riverpod/legacy.dart';

/// Tab utama di MainScreen, urut sesuai tampilannya di navigasi.
enum MainTab { tasks, calendar, analytics, assistant, profile }

/// Tab yang sedang dibuka (indeks [MainTab]).
final bottomNavIndexProvider = StateProvider<int>((ref) => 0);
