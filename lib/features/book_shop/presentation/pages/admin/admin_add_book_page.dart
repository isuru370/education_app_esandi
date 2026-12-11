import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/datasources/book_remote_datasource.dart';
import '../../../../../core/constants/book_subjects.dart';

class AdminAddBookPage extends StatefulWidget {
  const AdminAddBookPage({super.key});

  @override
  State<AdminAddBookPage> createState() => _AdminAddBookPageState();
}

class _AdminAddBookPageState extends State<AdminAddBookPage> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _subjectController = TextEditingController();
  final _gradeController = TextEditingController();
  final _priceController = TextEditingController();
  final _stockController = TextEditingController();

  final BookRemoteDatasource _datasource = BookRemoteDatasource();

  final ImagePicker _imagePicker = ImagePicker();

  File? _selectedImage;

  bool _isSaving = false;
  double _uploadProgress = 0;

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _descriptionController.dispose();
    _subjectController.dispose();
    _gradeController.dispose();
    _priceController.dispose();
    _stockController.dispose();

    super.dispose();
  }

  // ============================================================
  // PICK IMAGE
  // ============================================================

  Future<void> _pickImage() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );

      if (image == null) return;

      setState(() {
        _selectedImage = File(image.path);
      });
    } catch (e) {
      _showMessage('Failed to select image.', isError: true);
    }
  }

  // ============================================================
  // UPLOAD IMAGE
  // ============================================================

  Future<String?> _uploadImage(String bookId) async {
    if (_selectedImage == null) {
      return null;
    }

    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';

    final storageRef = FirebaseStorage.instance
        .ref()
        .child('book_covers')
        .child(bookId)
        .child(fileName);

    final uploadTask = storageRef.putFile(_selectedImage!);

    uploadTask.snapshotEvents.listen((snapshot) {
      if (!mounted) return;

      if (snapshot.totalBytes > 0) {
        setState(() {
          _uploadProgress = snapshot.bytesTransferred / snapshot.totalBytes;
        });
      }
    });

    final snapshot = await uploadTask;

    return snapshot.ref.getDownloadURL();
  }

  // ============================================================
  // SAVE BOOK
  // ============================================================

  Future<void> _saveBook() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
      _uploadProgress = 0;
    });

    try {
      final title = _titleController.text.trim();

      final author = _authorController.text.trim();

      final description = _descriptionController.text.trim();

      final subject = _subjectController.text.trim();

      final grade = _gradeController.text.trim();

      final price = double.parse(_priceController.text.trim());

      final stock = int.parse(_stockController.text.trim());

      // Create temporary ID first.
      final bookDoc = FirebaseFirestore.instance.collection('books').doc();

      final bookId = bookDoc.id;

      // Upload image.
      final imageUrl = await _uploadImage(bookId);

      // Add book.
      await _datasource.addBook(
        bookId: bookId,
        title: title,
        author: author,
        description: description,
        subject: subject,
        grade: grade,
        price: price,
        stock: stock,
        imageUrl: imageUrl,
      );

      if (!mounted) return;

      _showMessage('Book added successfully.');

      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      debugPrint('❌ Add book error: $e');

      if (!mounted) return;

      _showMessage('Failed to add book.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : const Color(0xFF16A34A),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Add Book',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E1B4B),
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _buildCoverSection(),

            const SizedBox(height: 24),

            _buildSectionTitle('Book Information'),

            const SizedBox(height: 12),

            _buildTextField(
              controller: _titleController,
              label: 'Book Title',
              hint: 'Enter book title',
              icon: Icons.menu_book_outlined,
            ),

            const SizedBox(height: 14),

            _buildTextField(
              controller: _authorController,
              label: 'Author',
              hint: 'Enter author name',
              icon: Icons.person_outline,
            ),

            const SizedBox(height: 14),

            _buildTextField(
              controller: _descriptionController,
              label: 'Description',
              hint: 'Enter book description',
              icon: Icons.description_outlined,
              maxLines: 4,
            ),

            const SizedBox(height: 24),

            _buildSectionTitle('Category'),

            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              initialValue: BookSubjects.all.contains(_subjectController.text)
                  ? _subjectController.text
                  : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Subject',
                prefixIcon: const Icon(Icons.subject_outlined),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              // M3: pick from the same list the shop filter uses.
              items: BookSubjects.all
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _subjectController.text = value ?? '';
                });
              },
              validator: (value) =>
                  value == null ? 'Please select a subject' : null,
            ),

            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              initialValue: BookSubjects.grades.contains(_gradeController.text)
                  ? _gradeController.text
                  : null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Grade',
                prefixIcon: const Icon(Icons.school_outlined),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              // M3: pick from a list (no typos like "Grae 9").
              items: BookSubjects.grades
                  .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _gradeController.text = value ?? '';
                });
              },
              validator: (value) =>
                  value == null ? 'Please select a grade' : null,
            ),

            const SizedBox(height: 24),

            _buildSectionTitle('Price & Stock'),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _priceController,
                    label: 'Price',
                    hint: '2500',
                    icon: Icons.payments_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: _buildTextField(
                    controller: _stockController,
                    label: 'Stock',
                    hint: '25',
                    icon: Icons.inventory_2_outlined,
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            if (_isSaving && _selectedImage != null) _buildUploadProgress(),

            const SizedBox(height: 10),

            _buildSaveButton(),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // COVER
  // ============================================================

  Widget _buildCoverSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Book Cover'),

        const SizedBox(height: 12),

        GestureDetector(
          onTap: _isSaving ? null : _pickImage,
          child: Container(
            width: double.infinity,
            height: 230,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: _selectedImage == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 55,
                        color: Colors.grey.shade400,
                      ),

                      const SizedBox(height: 12),

                      Text(
                        'Select Book Cover',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        'Tap to choose an image',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.file(
                      _selectedImage!,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  ),
          ),
        ),

        if (_selectedImage != null && !_isSaving)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.change_circle_outlined),
              label: const Text('Change Image'),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.bold,
        color: Color(0xFF1E1B4B),
      ),
    );
  }

  // ============================================================
  // TEXT FIELD
  // ============================================================

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      enabled: !_isSaving,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return '$label is required';
        }

        if (label == 'Price') {
          final price = double.tryParse(value.trim());

          if (price == null || price < 0) {
            return 'Enter a valid price';
          }
        }

        if (label == 'Stock') {
          final stock = int.tryParse(value.trim());

          if (stock == null || stock < 0) {
            return 'Enter a valid stock';
          }
        }

        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(13)),
          borderSide: BorderSide(color: Color(0xFF4F46E5), width: 1.5),
        ),
      ),
    );
  }

  // ============================================================
  // UPLOAD PROGRESS
  // ============================================================

  Widget _buildUploadProgress() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Uploading cover...',
          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
        ),

        const SizedBox(height: 7),

        LinearProgressIndicator(
          value: _uploadProgress,
          minHeight: 6,
          borderRadius: BorderRadius.circular(10),
          color: const Color(0xFF4F46E5),
        ),

        const SizedBox(height: 5),

        Text(
          '${(_uploadProgress * 100).toStringAsFixed(0)}%',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  // ============================================================
  // SAVE BUTTON
  // ============================================================

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isSaving ? null : _saveBook,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF4F46E5),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.grey.shade300,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: _isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_circle_outline),
        label: Text(
          _isSaving ? 'Adding Book...' : 'Add Book',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
