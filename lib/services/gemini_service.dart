import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  static const String apiKey =
      'YOUR_GEMINI_API_KEY'; // Akan diganti saat runtime
  GenerativeModel? _model;

  // Initialize Gemini with API key
  void initialize(String? customApiKey) {
    final key = customApiKey ?? apiKey;

    if (key.isEmpty || key == 'YOUR_GEMINI_API_KEY') {
      print('Warning: Gemini API key not set');
      return;
    }

    try {
      _model = GenerativeModel(model: 'gemini-2.5-flash', apiKey: key);
      print('Gemini initialized successfully');
    } catch (e) {
      print('Error initializing Gemini: $e');
    }
  }

  // Get nutrition information for food
  Future<Map<String, dynamic>?> getNutritionInfo(String foodName) async {
    if (_model == null) {
      print('Gemini not initialized');
      return null;
    }

    try {
      final prompt =
          '''
Berikan informasi nutrisi untuk makanan "$foodName" dalam format JSON berikut:
{
  "calories": "jumlah kalori (contoh: 250 kcal)",
  "carbohydrates": "jumlah karbohidrat (contoh: 45g)",
  "protein": "jumlah protein (contoh: 12g)",
  "fat": "jumlah lemak (contoh: 8g)",
  "fiber": "jumlah serat (contoh: 3g)",
  "description": "deskripsi singkat tentang makanan ini (1-2 kalimat)"
}

Berikan nilai rata-rata per porsi (100g atau 1 porsi standar). Hanya berikan JSON, tanpa penjelasan tambahan.
''';

      print('Requesting nutrition info from Gemini for: $foodName');

      final content = [Content.text(prompt)];
      final response = await _model!.generateContent(content);

      if (response.text != null) {
        final text = response.text!;
        print('Gemini response received');

        // Parse JSON from response
        final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(text);
        if (jsonMatch != null) {
          final jsonString = jsonMatch.group(0);

          // Manual parsing untuk menghindari masalah dengan format
          final nutrition = _parseNutritionFromText(text, foodName);
          return nutrition;
        }
      }

      return null;
    } catch (e) {
      print('Error getting nutrition from Gemini: $e');
      return null;
    }
  }

  // Parse nutrition info from Gemini text response
  Map<String, dynamic> _parseNutritionFromText(String text, String foodName) {
    // Extract values using regex
    final caloriesMatch = RegExp(r'"calories":\s*"([^"]+)"').firstMatch(text);
    final carbsMatch = RegExp(r'"carbohydrates":\s*"([^"]+)"').firstMatch(text);
    final proteinMatch = RegExp(r'"protein":\s*"([^"]+)"').firstMatch(text);
    final fatMatch = RegExp(r'"fat":\s*"([^"]+)"').firstMatch(text);
    final fiberMatch = RegExp(r'"fiber":\s*"([^"]+)"').firstMatch(text);
    final descMatch = RegExp(r'"description":\s*"([^"]+)"').firstMatch(text);

    return {
      'calories': caloriesMatch?.group(1) ?? 'N/A',
      'carbohydrates': carbsMatch?.group(1) ?? 'N/A',
      'protein': proteinMatch?.group(1) ?? 'N/A',
      'fat': fatMatch?.group(1) ?? 'N/A',
      'fiber': fiberMatch?.group(1) ?? 'N/A',
      'description': descMatch?.group(1) ?? 'Informasi nutrisi untuk $foodName',
    };
  }

  // Get detailed description of food
  Future<String?> getFoodDescription(String foodName) async {
    if (_model == null) {
      print('Gemini not initialized');
      return null;
    }

    try {
      final prompt =
          '''
Jelaskan makanan "$foodName" dalam 2-3 kalimat. 
Fokus pada asal makanan, karakteristik utama, dan fakta menarik.
Gunakan bahasa Indonesia yang mudah dipahami.
''';

      final content = [Content.text(prompt)];
      final response = await _model!.generateContent(content);

      return response.text;
    } catch (e) {
      print('Error getting description from Gemini: $e');
      return null;
    }
  }

  // Get cooking tips
  Future<String?> getCookingTips(String foodName) async {
    if (_model == null) {
      print('Gemini not initialized');
      return null;
    }

    try {
      final prompt =
          '''
Berikan 3 tips memasak untuk "$foodName" dalam format bullet points.
Gunakan bahasa Indonesia yang singkat dan praktis.
''';

      final content = [Content.text(prompt)];
      final response = await _model!.generateContent(content);

      return response.text;
    } catch (e) {
      print('Error getting cooking tips from Gemini: $e');
      return null;
    }
  }
}
