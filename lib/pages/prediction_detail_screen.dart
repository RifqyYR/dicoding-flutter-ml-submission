import 'package:flutter/material.dart';
import 'dart:io';
import '../services/mealdb_service.dart';
import '../services/gemini_service.dart';
import 'package:shimmer/shimmer.dart';

class PredictionDetailScreen extends StatefulWidget {
  final File imageFile;
  final Map<String, dynamic> predictionResult;

  const PredictionDetailScreen({
    super.key,
    required this.imageFile,
    required this.predictionResult,
  });

  @override
  State<PredictionDetailScreen> createState() => _PredictionDetailScreenState();
}

class _PredictionDetailScreenState extends State<PredictionDetailScreen> {
  final MealDBService _mealDBService = MealDBService();
  final GeminiService _geminiService = GeminiService();

  List<Map<String, dynamic>> _relatedMeals = [];
  Map<String, dynamic>? _nutritionInfo;
  bool _isLoadingMeals = true;
  bool _isLoadingNutrition = true;
  String? _geminiApiKey;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final foodName = widget.predictionResult['label'] as String;

    // Load MealDB data
    _loadMealDBData(foodName);

    // Load Nutrition from Gemini
    _loadNutritionData(foodName);
  }

  Future<void> _loadMealDBData(String foodName) async {
    setState(() => _isLoadingMeals = true);

    try {
      final meals = await _mealDBService.searchMealsWithFallback(foodName);
      setState(() {
        _relatedMeals = meals.take(3).toList(); // Ambil 3 hasil teratas
        _isLoadingMeals = false;
      });
    } catch (e) {
      print('Error loading MealDB data: $e');
      setState(() => _isLoadingMeals = false);
    }
  }

  Future<void> _loadNutritionData(String foodName) async {
    setState(() => _isLoadingNutrition = true);
    print("Gemini API key: $_geminiApiKey");

    try {
      // Check if user has set API key
      _geminiService.initialize(_geminiApiKey);

      final nutrition = await _geminiService.getNutritionInfo(foodName);
      setState(() {
        _nutritionInfo = nutrition;
        _isLoadingNutrition = false;
      });
    } catch (e) {
      print('Error loading nutrition data: $e');
      setState(() => _isLoadingNutrition = false);
    }
  }

  void _showApiKeyDialog() {
    final controller = TextEditingController(text: _geminiApiKey ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gemini API Key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan Gemini API Key untuk mendapatkan informasi nutrisi:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'AIza...',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 8),
            Text(
              'Dapatkan API key di: ai.google.dev',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _geminiApiKey = controller.text.trim();
              });
              Navigator.pop(context);
              _loadNutritionData(widget.predictionResult['label'] as String);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final foodName = widget.predictionResult['label'] as String;
    final confidence = widget.predictionResult['confidence'] as double;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Detail Prediksi',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Section
            _buildImageSection(),

            // Basic Info Section
            _buildBasicInfoSection(foodName, confidence),

            // Top Predictions
            _buildTopPredictionsSection(),

            // Nutrition Section (Gemini API)
            _buildNutritionSection(),

            // Related Meals Section (MealDB API)
            _buildRelatedMealsSection(),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildImageSection() {
    return Hero(
      tag: 'food_image',
      child: Container(
        width: double.infinity,
        height: 300,
        decoration: BoxDecoration(
          image: DecorationImage(
            image: FileImage(widget.imageFile),
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withOpacity(0.7)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBasicInfoSection(String foodName, double confidence) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  foodName,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.green[100],
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: Colors.green[700],
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${(confidence * 100).toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green[700],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.insights, size: 16, color: Colors.grey[600]),
              const SizedBox(width: 6),
              Text(
                'Confidence Score',
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopPredictionsSection() {
    final topPredictions = widget.predictionResult['topPredictions'] as List?;

    if (topPredictions == null || topPredictions.length <= 1) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Prediksi Lainnya',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...topPredictions.skip(1).map((pred) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    pred['label'] as String,
                    style: const TextStyle(fontSize: 14),
                  ),
                  Text(
                    '${(pred['confidence'] * 100).toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildNutritionSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.restaurant, color: Colors.orange[700]),
                  const SizedBox(width: 8),
                  const Text(
                    'Informasi Nutrisi',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (_nutritionInfo == null && !_isLoadingNutrition)
                IconButton(
                  onPressed: _showApiKeyDialog,
                  icon: const Icon(Icons.settings),
                  tooltip: 'Set API Key',
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Powered by Gemini AI',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          const SizedBox(height: 16),

          if (_isLoadingNutrition)
            _buildNutritionShimmer()
          else if (_nutritionInfo != null)
            _buildNutritionContent()
          else
            _buildNutritionError(),
        ],
      ),
    );
  }

  Widget _buildNutritionShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Column(
        children: List.generate(5, (index) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildNutritionContent() {
    final nutritionItems = [
      {
        'icon': Icons.local_fire_department,
        'label': 'Kalori',
        'value': _nutritionInfo!['calories'],
        'color': Colors.red,
      },
      {
        'icon': Icons.grain,
        'label': 'Karbohidrat',
        'value': _nutritionInfo!['carbohydrates'],
        'color': Colors.orange,
      },
      {
        'icon': Icons.fitness_center,
        'label': 'Protein',
        'value': _nutritionInfo!['protein'],
        'color': Colors.blue,
      },
      {
        'icon': Icons.water_drop,
        'label': 'Lemak',
        'value': _nutritionInfo!['fat'],
        'color': Colors.amber,
      },
      {
        'icon': Icons.eco,
        'label': 'Serat',
        'value': _nutritionInfo!['fiber'],
        'color': Colors.green,
      },
    ];

    return Column(
      children: [
        ...nutritionItems.map((item) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: (item['color'] as Color).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (item['color'] as Color).withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: item['color'] as Color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    item['icon'] as IconData,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['label'] as String,
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['value'] as String,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
        if (_nutritionInfo!['description'] != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _nutritionInfo!['description'] as String,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[700],
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNutritionError() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Column(
        children: [
          Icon(Icons.api, size: 48, color: Colors.orange[700]),
          const SizedBox(height: 12),
          Text(
            'Gemini API Key belum diatur',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.orange[900],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap tombol setting di atas untuk memasukkan API key',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey[700]),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _showApiKeyDialog,
            icon: const Icon(Icons.vpn_key),
            label: const Text('Set API Key'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelatedMealsSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.menu_book, color: Colors.blue[700]),
              const SizedBox(width: 8),
              const Text(
                'Resep Terkait',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Dari TheMealDB',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          const SizedBox(height: 16),

          if (_isLoadingMeals)
            _buildMealsShimmer()
          else if (_relatedMeals.isNotEmpty)
            _buildMealsList()
          else
            _buildNoMealsFound(),
        ],
      ),
    );
  }

  Widget _buildMealsShimmer() {
    return Column(
      children: List.generate(2, (index) {
        return Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            height: 120,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildMealsList() {
    return Column(
      children: _relatedMeals.map((meal) {
        return _buildMealCard(meal);
      }).toList(),
    );
  }

  Widget _buildMealCard(Map<String, dynamic> meal) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _showMealDetails(meal),
        borderRadius: BorderRadius.circular(12),
        child: Row(
          children: [
            // Meal Image
            ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                bottomLeft: Radius.circular(12),
              ),
              child: Image.network(
                meal['strMealThumb'] ?? '',
                width: 100,
                height: 100,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 100,
                    height: 100,
                    color: Colors.grey[300],
                    child: const Icon(Icons.restaurant),
                  );
                },
              ),
            ),
            // Meal Info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meal['strMeal'] ?? 'Unknown',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.public, size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            meal['strArea'] ?? 'International',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.category, size: 14, color: Colors.grey[600]),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            meal['strCategory'] ?? 'Food',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Colors.grey[400],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoMealsFound() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 48, color: Colors.grey[400]),
          const SizedBox(height: 12),
          Text(
            'Tidak ada resep terkait',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Coba makanan lain untuk melihat resep',
            style: TextStyle(fontSize: 13, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  void _showMealDetails(Map<String, dynamic> meal) {
    final ingredients = _mealDBService.parseIngredients(meal);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                // Handle bar
                Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Content
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(20),
                    children: [
                      // Image
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          meal['strMealThumb'] ?? '',
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Title
                      Text(
                        meal['strMeal'] ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Category & Area
                      Wrap(
                        spacing: 8,
                        children: [
                          Chip(
                            label: Text(meal['strCategory'] ?? 'Food'),
                            avatar: const Icon(Icons.category, size: 16),
                            backgroundColor: Colors.blue[50],
                          ),
                          Chip(
                            label: Text(meal['strArea'] ?? 'International'),
                            avatar: const Icon(Icons.public, size: 16),
                            backgroundColor: Colors.green[50],
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Ingredients
                      const Text(
                        'Bahan-bahan',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...ingredients.map((ing) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${ing['ingredient']} - ${ing['measure']}',
                                  style: const TextStyle(fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      const SizedBox(height: 24),

                      // Instructions
                      const Text(
                        'Cara Membuat',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        meal['strInstructions'] ?? 'No instructions available',
                        style: const TextStyle(fontSize: 15, height: 1.6),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
