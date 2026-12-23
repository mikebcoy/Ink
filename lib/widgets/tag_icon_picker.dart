import 'package:flutter/material.dart';

const List<IconData> tagIcons = [
  Icons.movie_outlined,
  Icons.theaters_outlined,
  Icons.local_movies_outlined,
  Icons.tv_outlined,
  Icons.menu_book_outlined,
  Icons.library_books_outlined,
  Icons.book_outlined,
  Icons.auto_stories,
  Icons.headphones_outlined,
  Icons.headset_mic_outlined,
  Icons.directions_walk_outlined,
  Icons.restaurant_outlined,
  Icons.restaurant_menu_outlined,
  Icons.local_dining_outlined,
  Icons.travel_explore_outlined,
  Icons.flight_outlined,
  Icons.luggage_outlined,
  Icons.directions_car_outlined,
  Icons.hotel_outlined,
  Icons.sports_basketball_outlined,
  Icons.fitness_center_outlined,
  Icons.pool_outlined,
  Icons.hiking_outlined,
  Icons.photo_camera_outlined,
  Icons.image_outlined,
  Icons.brush_outlined,
  Icons.local_cafe_outlined,
  Icons.videogame_asset_outlined,
  Icons.computer_outlined,
  Icons.phone_iphone_outlined,
  Icons.music_note_outlined,
  Icons.album_outlined,
  Icons.place_outlined,
  Icons.home_outlined,
  Icons.work_outline,
  Icons.favorite_border,
  Icons.health_and_safety_outlined,
  Icons.auto_stories_outlined,
  Icons.workspaces_outline,
  Icons.sell_outlined,
  Icons.checklist_outlined,
  Icons.task_alt_outlined,
  Icons.bookmark_border,
  Icons.folder_outlined,
  Icons.category_outlined,
  Icons.eco_outlined,
  Icons.nature_outlined,
  Icons.palette_outlined,
  Icons.lightbulb_outline,
  Icons.shopping_bag_outlined,
  Icons.pets_outlined,
  Icons.flight_takeoff_outlined,
  Icons.self_improvement_outlined,
  Icons.directions_bike_outlined,
  Icons.event_note_outlined,
  Icons.science_outlined,
  Icons.school_outlined,
  Icons.language_outlined,
  Icons.cake_outlined,
  Icons.spa_outlined,
  Icons.sailing_outlined,
  Icons.nightlife_outlined,
  Icons.movie_creation_outlined,
  Icons.star_border,
];

IconData tagIconFromCodePoint(int codePoint) {
  for (final icon in tagIcons) {
    if (icon.codePoint == codePoint) return icon;
  }
  return IconData(codePoint, fontFamily: 'MaterialIcons');
}

Future<int?> showTagIconPicker(
  BuildContext context, {
  required int selectedCodePoint,
}) => showModalBottomSheet<int>(
  context: context,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: tagIcons.map((icon) {
          final selected = icon.codePoint == selectedCodePoint;
          return IconButton.filledTonal(
            isSelected: selected,
            onPressed: () => Navigator.pop(context, icon.codePoint),
            icon: Icon(icon),
          );
        }).toList(),
      ),
    ),
  ),
);
