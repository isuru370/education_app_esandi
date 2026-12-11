import 'package:flutter/material.dart';

import '../../../../core/constants/exam_categories.dart';
import '../../data/datasources/exam_csv_datasource.dart';
import '../../data/datasources/exam_csv_file_picker.dart';
import '../../data/model/exam_question_model.dart';
import 'preview_exam_paper_page.dart';

class UploadExamPaperPage extends StatefulWidget {
  const UploadExamPaperPage({super.key});

  @override
  State<UploadExamPaperPage> createState() => _UploadExamPaperPageState();
}

class _UploadExamPaperPageState extends State<UploadExamPaperPage> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  int? _selectedYear;
  final _durationController = TextEditingController(text: '60');

  final ExamCsvFilePicker _filePicker = const ExamCsvFilePicker();
  final ExamCsvDatasource _csvDatasource = const ExamCsvDatasource();

  String? _selectedSubject;
  String? _selectedGrade;
  String _selectedCategory = ExamCategories.pastPapers;
  bool _isPremiumPaper = false;

  ExamCsvFile? _selectedFile;
  List<ExamQuestionModel> _questions = [];

  bool _isReadingCsv = false;

  final List<String> _subjects = [
    'Mathematics',
    'Science',
    'English',
    'Physics',
    'Chemistry',
    'Biology',
  ];

  final List<String> _grades = [
    'Grade 6',
    'Grade 7',
    'Grade 8',
    'Grade 9',
    'Grade 10',
    'Grade 11',
    'Grade 12',
    'Grade 13',
  ];

  final List<int> _years = List.generate(
    15,
    (index) => DateTime.now().year - 10 + index,
  );

  final List<int> _durationOptions = [30, 45, 60, 90, 120, 180];

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _pickCsv() async {
    try {
      final file = await _filePicker.pickCsv();

      if (file == null) {
        return;
      }

      setState(() {
        _isReadingCsv = true;
        _selectedFile = file;
        _questions = [];
      });

      final questions = _csvDatasource.parseCsv(file.bytes);

      if (!mounted) return;

      setState(() {
        _questions = questions;
        _isReadingCsv = false;
      });

      _showMessage(
        'CSV loaded successfully. '
        questions.length == 1
            ? '1 question found.'
            : '${questions.length} questions found.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isReadingCsv = false;
        _selectedFile = null;
        _questions = [];
      });

      _showError(
        e is FormatException
            ? e.message
            : 'Could not read the CSV file. Please check the format.',
      );
    }
  }

  void _previewQuestions() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedFile == null) {
      _showError('Please select a CSV file.');
      return;
    }

    if (_questions.isEmpty) {
      _showError('No questions found in the selected CSV file.');
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ExamQuestionsPreviewPage(
          title: _titleController.text.trim(),
          subject: _selectedSubject!,
          grade: _selectedGrade!,
          year: _selectedYear!,
          durationMinutes: int.parse(_durationController.text.trim()),
          category: _selectedCategory,
          isPremium: _isPremiumPaper ||
              ExamCategories.isPremiumCategory(_selectedCategory),
          fileName: _selectedFile!.name,
          questions: _questions,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF059669),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Upload Exam Paper',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Colors.grey.shade200),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          // M7: re-validate a field as soon as the user changes it, so old
          // errors disappear once the field is filled.
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ✅ Section Header
                _buildSectionHeader(
                  icon: Icons.note_add_rounded,
                  title: 'Paper Details',
                  subtitle: 'Fill in the exam paper information',
                ),

                const SizedBox(height: 24),

                // ✅ Paper Title
                _buildTextField(
                  controller: _titleController,
                  label: 'Paper Title',
                  hint: 'e.g. Mathematics Term Test 01',
                  icon: Icons.title_rounded,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter paper title';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                // ✅ Subject & Grade Row - FIXED with Expanded
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: _buildDropdownField<String>(
                        value: _selectedSubject,
                        label: 'Subject',
                        items: _subjects,
                        icon: Icons.book_rounded,
                        onChanged: (value) {
                          setState(() {
                            _selectedSubject = value;
                          });
                        },
                        validator: (value) {
                          if (value == null) {
                            return 'Please select subject';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: _buildDropdownField<String>(
                        value: _selectedGrade,
                        label: 'Grade',
                        items: _grades,
                        icon: Icons.school_rounded,
                        onChanged: (value) {
                          setState(() {
                            _selectedGrade = value;
                          });
                        },
                        validator: (value) {
                          if (value == null) {
                            return 'Please select grade';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Category (H6) – same list the dashboard / papers page use.
                _buildDropdownField<String>(
                  value: _selectedCategory,
                  label: 'Category',
                  items: ExamCategories.all,
                  icon: Icons.category_rounded,
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedCategory = value;
                    });
                  },
                  validator: (value) =>
                      value == null ? 'Please select category' : null,
                ),
                if (ExamCategories.isPremiumCategory(_selectedCategory))
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 4),
                    child: Text(
                      'Papers in this category are premium only.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                else
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isPremiumPaper,
                    onChanged: (value) {
                      setState(() => _isPremiumPaper = value);
                    },
                    title: const Text('Premium only'),
                    subtitle: const Text(
                      'Free users will see this paper locked',
                    ),
                  ),

                const SizedBox(height: 16),

                // ✅ Year & Duration Row - FIXED with Expanded
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: _buildDropdownField<int>(
                        value: _selectedYear,
                        label: 'Year',
                        items: _years.map((e) => e.toString()).toList(),
                        icon: Icons.calendar_today_rounded,
                        onChanged: (value) {
                          setState(() {
                            _selectedYear = int.tryParse(value!);
                          });
                        },
                        validator: (value) {
                          if (value == null) {
                            return 'Please select year';
                          }
                          return null;
                        },
                        isInt: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: _buildTextField(
                        controller: _durationController,
                        label: 'Duration',
                        hint: '60',
                        icon: Icons.timer_rounded,
                        suffix: 'min',
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          final duration = int.tryParse(value?.trim() ?? '');
                          if (duration == null || duration <= 0) {
                            return 'Enter valid duration';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // ✅ Duration Quick Chips
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _durationOptions.map((duration) {
                      final isSelected =
                          _durationController.text.trim() ==
                          duration.toString();
                      return FilterChip(
                        label: Text('$duration min'),
                        selected: isSelected,
                        onSelected: (_) {
                          setState(() {
                            _durationController.text = duration.toString();
                          });
                        },
                        backgroundColor: Colors.grey.shade100,
                        selectedColor: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                        checkmarkColor: const Color(0xFF4F46E5),
                        labelStyle: TextStyle(
                          color: isSelected
                              ? const Color(0xFF4F46E5)
                              : Colors.grey.shade700,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                        side: isSelected
                            ? const BorderSide(
                                color: Color(0xFF4F46E5),
                                width: 1.5,
                              )
                            : null,
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 28),
                const Divider(height: 1, color: Colors.grey),
                const SizedBox(height: 24),

                // ✅ CSV Section Header
                _buildSectionHeader(
                  icon: Icons.upload_file_rounded,
                  title: 'CSV File',
                  subtitle: 'Upload questions from a CSV file',
                ),

                const SizedBox(height: 16),

                // ✅ CSV File Selection
                InkWell(
                  onTap: _isReadingCsv ? null : _pickCsv,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _selectedFile != null
                          ? const Color(0xFF059669).withValues(alpha: 0.05)
                          : Colors.white,
                      border: Border.all(
                        color: _selectedFile != null
                            ? const Color(0xFF059669)
                            : Colors.grey.shade300,
                        width: _selectedFile != null ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.05),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: _isReadingCsv
                        ? const Row(
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF4F46E5),
                                ),
                              ),
                              SizedBox(width: 16),
                              Text(
                                'Reading CSV...',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Color(0xFF4F46E5),
                                ),
                              ),
                            ],
                          )
                        : _selectedFile == null
                        ? Column(
                            children: [
                              Icon(
                                Icons.upload_file_rounded,
                                size: 48,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Tap to select CSV file',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              Text(
                                'Supported format: .csv',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF059669,
                                  ).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.description_rounded,
                                  size: 30,
                                  color: Color(0xFF059669),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _selectedFile!.name,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1E1B4B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.quiz_rounded,
                                          size: 14,
                                          color: Colors.grey.shade600,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          _questions.length == 1
                                              ? '1 question found'
                                              : '${_questions.length} questions found',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: const Color(0xFF059669),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _pickCsv,
                                icon: const Icon(Icons.change_circle_rounded),
                                label: const Text('Change'),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF4F46E5),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

                // ✅ CSV Format Hint
                Padding(
                  padding: const EdgeInsets.only(top: 12, left: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: Colors.grey.shade500,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          // H12: matches what the parser accepts.
                          ExamCsvDatasource.formatHint,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // ✅ Preview Button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _previewQuestions,
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          _selectedFile != null && _questions.isNotEmpty
                          ? const Color(0xFF4F46E5)
                          : Colors.grey.shade400,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      Icons.preview_rounded,
                      size: 22,
                      color: _selectedFile != null && _questions.isNotEmpty
                          ? Colors.white
                          : Colors.grey.shade600,
                    ),
                    label: Text(
                      'Preview Questions',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _selectedFile != null && _questions.isNotEmpty
                            ? Colors.white
                            : Colors.grey.shade600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ✅ Section Header Widget
  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: const Color(0xFF4F46E5), size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E1B4B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 50),
          child: Text(
            subtitle,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
        ),
      ],
    );
  }

  // ✅ Text Field Widget
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    String? suffix,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFF4F46E5)),
        suffixText: suffix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDC2626), width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      validator: validator,
    );
  }

  // ✅ Dropdown Field Widget - FIXED
  Widget _buildDropdownField<T>({
    required T? value,
    required String label,
    required List<String> items,
    required IconData icon,
    required ValueChanged<String?> onChanged,
    required String? Function(String?)? validator,
    bool isInt = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      child: DropdownButtonFormField<String>(
        initialValue: value?.toString(),
        isExpanded: true, // ✅ This prevents overflow
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF4F46E5)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: true,
          fillColor: Colors.white,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFDC2626), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
        items: items.map((item) {
          return DropdownMenuItem<String>(
            value: item,
            child: Text(
              item,
              overflow: TextOverflow.ellipsis, // ✅ Prevents overflow
            ),
          );
        }).toList(),
        onChanged: onChanged,
        validator: validator,
        icon: const Icon(Icons.arrow_drop_down), // ✅ Custom icon
        iconSize: 24,
        iconEnabledColor: const Color(0xFF4F46E5),
        style: const TextStyle(fontSize: 14, color: Color(0xFF1E1B4B)),
      ),
    );
  }
}
