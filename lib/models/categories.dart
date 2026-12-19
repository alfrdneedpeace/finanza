import 'package:flutter/material.dart';

class Cat {
  const Cat(this.name, this.icon, this.color);
  final String name;
  final IconData icon;
  final Color color;
}

const incomeCategories = [
  Cat('Gaji', Icons.work_outline, Color(0xFF10B981)),
  Cat('Uang saku', Icons.savings_outlined, Color(0xFF14B8A6)),
  Cat('Bonus', Icons.card_giftcard_outlined, Color(0xFF84CC16)),
  Cat('Lain-lain', Icons.more_horiz, Color(0xFF94A3B8)),
];

const expenseCategories = [
  Cat('Makan & Minum', Icons.restaurant_outlined, Color(0xFFF59E0B)),
  Cat('Transportasi', Icons.directions_car_outlined, Color(0xFF3B82F6)),
  Cat('Kebutuhan', Icons.home_outlined, Color(0xFF8B5CF6)),
  Cat('Hiburan', Icons.movie_outlined, Color(0xFFEC4899)),
  Cat('Rokok', Icons.smoking_rooms_outlined, Color(0xFF78716C)),
  Cat('Belanja', Icons.shopping_bag_outlined, Color(0xFFF97316)),
  Cat('Tagihan', Icons.receipt_outlined, Color(0xFF06B6D4)),
  Cat('Lain-lain', Icons.more_horiz, Color(0xFF94A3B8)),
  Cat('Infaq & Sedekah', Icons.volunteer_activism_outlined, Color(0xFF10B981)),
];

/// Cari kategori berdasarkan nama (cadangan netral jika tidak dikenal).
Cat categoryOf(String name) {
  for (final c in [...expenseCategories, ...incomeCategories]) {
    if (c.name == name) return c;
  }
  return Cat(name, Icons.category_outlined, const Color(0xFF94A3B8));
}
