import 'dart:convert';
import 'package:http/http.dart' as http;

class MealDBService {
  static const String baseUrl = 'https://www.themealdb.com/api/json/v1/1';

  // Search meals by name
  Future<List<Map<String, dynamic>>> searchMeals(String query) async {
    try {
      print('Searching MealDB for: $query');

      final response = await http.get(
        Uri.parse('$baseUrl/search.php?s=$query'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['meals'] != null) {
          final meals = List<Map<String, dynamic>>.from(data['meals']);
          print('Found ${meals.length} meals from MealDB');
          return meals;
        } else {
          print('No meals found for: $query');
          return [];
        }
      } else {
        print('MealDB API error: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error fetching from MealDB: $e');
      return [];
    }
  }

  // Get meal details by ID
  Future<Map<String, dynamic>?> getMealById(String id) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/lookup.php?i=$id'));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['meals'] != null && data['meals'].isNotEmpty) {
          return data['meals'][0];
        }
      }
      return null;
    } catch (e) {
      print('Error fetching meal details: $e');
      return null;
    }
  }

  // Parse ingredients from meal data
  List<Map<String, String>> parseIngredients(Map<String, dynamic> meal) {
    final ingredients = <Map<String, String>>[];

    for (int i = 1; i <= 20; i++) {
      final ingredient = meal['strIngredient$i'];
      final measure = meal['strMeasure$i'];

      if (ingredient != null &&
          ingredient.toString().trim().isNotEmpty &&
          ingredient.toString().trim() != 'null') {
        ingredients.add({
          'ingredient': ingredient.toString().trim(),
          'measure': measure?.toString().trim() ?? '',
        });
      }
    }

    return ingredients;
  }

  // Search meals with better fallback for Indonesian food
  Future<List<Map<String, dynamic>>> searchMealsWithFallback(
    String foodName,
  ) async {
    // Try exact search first
    var meals = await searchMeals(foodName);

    if (meals.isEmpty) {
      // Try searching common English translations
      final translations = {
        'Nasi Goreng': 'Fried Rice',
        'Ayam Goreng': 'Fried Chicken',
        'Rendang': 'Rendang',
        'Sate': 'Satay',
        'Bakso': 'Meatball',
        'Soto': 'Soup',
        'Gulai': 'Curry',
        'Ikan Bakar': 'Grilled Fish',
        'Ikan Goreng': 'Fried Fish',
        'Pempek': 'Fish Cake',
      };

      // Try to find translation
      for (var entry in translations.entries) {
        if (foodName.toLowerCase().contains(entry.key.toLowerCase())) {
          meals = await searchMeals(entry.value);
          if (meals.isNotEmpty) break;
        }
      }

      // If still empty, try generic terms
      if (meals.isEmpty) {
        if (foodName.toLowerCase().contains('ayam') ||
            foodName.toLowerCase().contains('chicken')) {
          meals = await searchMeals('chicken');
        } else if (foodName.toLowerCase().contains('ikan') ||
            foodName.toLowerCase().contains('fish')) {
          meals = await searchMeals('fish');
        } else if (foodName.toLowerCase().contains('nasi') ||
            foodName.toLowerCase().contains('rice')) {
          meals = await searchMeals('rice');
        }
      }
    }

    return meals;
  }
}
