import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../../data/datasources/book_remote_datasource.dart';
import '../../../data/model/book_model.dart';
import '../../../../../core/constants/book_subjects.dart';

class AdminEditBookPage extends StatefulWidget {
  final BookModel book;

  const AdminEditBookPage({
    super.key,
    required this.book,
  });

  @override
  State<AdminEditBookPage> createState() =>
      _AdminEditBookPageState();
}

class _AdminEditBookPageState
    extends State<AdminEditBookPage> {
  final _formKey = GlobalKey<FormState>();

  final _titleController =
      TextEditingController();
  final _authorController =
      TextEditingController();
  final _descriptionController =
      TextEditingController();
  final _subjectController =
      TextEditingController();
  final _gradeController =
      TextEditingController();
  final _priceController =
      TextEditingController();
  final _stockController =
      TextEditingController();

  final BookRemoteDatasource _datasource =
      BookRemoteDatasource();

  final ImagePicker _imagePicker =
      ImagePicker();

  File? _newImage;

  bool _isSaving = false;
  bool _isActive = true;

  @override
  void initState() {
    super.initState();

    final book = widget.book;

    _titleController.text = book.title;
    _authorController.text = book.author;
    _descriptionController.text =
        book.description;
    _subjectController.text = book.subject;
    _gradeController.text = book.grade;
    _priceController.text =
        book.price.toStringAsFixed(2);
    _stockController.text =
        book.stock.toString();

    _isActive = book.isActive;
  }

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
  // PICK NEW IMAGE
  // ============================================================

  Future<void> _pickImage() async {
    try {
      final image =
          await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );

      if (image == null) return;

      setState(() {
        _newImage = File(image.path);
      });
    } catch (e) {
      _showMessage(
        'Failed to select image.',
        isError: true,
      );
    }
  }

  // ============================================================
  // UPLOAD NEW IMAGE
  // ============================================================

  Future<String?> _uploadNewImage() async {
    if (_newImage == null) {
      return widget.book.imageUrl;
    }

    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}.jpg';

    final ref = FirebaseStorage.instance
        .ref()
        .child('book_covers')
        .child(widget.book.id)
        .child(fileName);

    final snapshot =
        await ref.putFile(_newImage!);

    return snapshot.ref.getDownloadURL();
  }

  // ============================================================
  // SAVE
  // ============================================================

  Future<void> _saveBook() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final price = double.parse(
        _priceController.text.trim(),
      );

      final stock = int.parse(
        _stockController.text.trim(),
      );

      final imageUrl =
          await _uploadNewImage();

      await _datasource.updateBook(
        bookId: widget.book.id,
        title: _titleController.text.trim(),
        author: _authorController.text.trim(),
        description:
            _descriptionController.text.trim(),
        subject:
            _subjectController.text.trim(),
        grade: _gradeController.text.trim(),
        price: price,
        stock: stock,
        imageUrl: imageUrl,
        isActive: _isActive,
      );

      if (!mounted) return;

      _showMessage(
        'Book updated successfully.',
      );

      await Future.delayed(
        const Duration(milliseconds: 500),
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      debugPrint(
        '❌ Update book error: $e',
      );

      if (!mounted) return;

      _showMessage(
        'Failed to update book.',
        isError: true,
      );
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

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Colors.red
            : const Color(0xFF16A34A),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Edit Book',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor:
            Colors.white,
        foregroundColor:
            const Color(0xFF1E1B4B),
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding:
              const EdgeInsets.all(20),
          children: [
            _buildCover(),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Book Information',
            ),

            const SizedBox(height: 12),

            _buildTextField(
              controller:
                  _titleController,
              label: 'Book Title',
              icon:
                  Icons.menu_book_outlined,
            ),

            const SizedBox(height: 14),

            _buildTextField(
              controller:
                  _authorController,
              label: 'Author',
              icon:
                  Icons.person_outline,
            ),

            const SizedBox(height: 14),

            _buildTextField(
              controller:
                  _descriptionController,
              label: 'Description',
              icon:
                  Icons.description_outlined,
              maxLines: 4,
            ),

            const SizedBox(height: 24),

            _buildSectionTitle(
              'Category',
            ),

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

            _buildSectionTitle(
              'Price & Stock',
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller:
                        _priceController,
                    label: 'Price',
                    icon:
                        Icons.payments_outlined,
                    keyboardType:
                        const TextInputType
                            .numberWithOptions(
                      decimal: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildTextField(
                    controller:
                        _stockController,
                    label: 'Stock',
                    icon:
                        Icons
                            .inventory_2_outlined,
                    keyboardType:
                        TextInputType.number,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            _buildActiveSwitch(),

            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed:
                    _isSaving
                        ? null
                        : _saveBook,
                style:
                    ElevatedButton.styleFrom(
                  backgroundColor:
                      const Color(
                    0xFF4F46E5,
                  ),
                  foregroundColor:
                      Colors.white,
                  elevation: 0,
                  shape:
                      RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(
                      14,
                    ),
                  ),
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child:
                            CircularProgressIndicator(
                          strokeWidth: 2,
                          color:
                              Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.save_outlined,
                      ),
                label: Text(
                  _isSaving
                      ? 'Saving...'
                      : 'Save Changes',
                  style:
                      const TextStyle(
                    fontWeight:
                        FontWeight.w600,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // COVER
  // ============================================================

  Widget _buildCover() {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Book Cover',
        ),

        const SizedBox(height: 12),

        Center(
          child: Container(
            width: 150,
            height: 200,
            decoration:
                BoxDecoration(
              color:
                  Colors.grey.shade100,
              borderRadius:
                  BorderRadius.circular(
                14,
              ),
            ),
            child: ClipRRect(
              borderRadius:
                  BorderRadius.circular(
                14,
              ),
              child: _newImage != null
                  ? Image.file(
                      _newImage!,
                      fit: BoxFit.cover,
                    )
                  : widget.book
                                  .imageUrl !=
                              null &&
                          widget.book
                              .imageUrl!
                              .isNotEmpty
                      ? Image.network(
                          widget.book
                              .imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder:
                              (
                            context,
                            error,
                            stackTrace,
                          ) {
                            return const Icon(
                              Icons
                                  .menu_book_outlined,
                              size: 45,
                              color:
                                  Colors.grey,
                            );
                          },
                        )
                      : const Icon(
                          Icons
                              .menu_book_outlined,
                          size: 45,
                          color:
                              Colors.grey,
                        ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        Center(
          child: OutlinedButton.icon(
            onPressed:
                _isSaving
                    ? null
                    : _pickImage,
            icon: const Icon(
              Icons
                  .photo_library_outlined,
            ),
            label: const Text(
              'Change Cover',
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // ACTIVE SWITCH
  // ============================================================

  Widget _buildActiveSwitch() {
    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      decoration:
          BoxDecoration(
        color: Colors.white,
        borderRadius:
            BorderRadius.circular(
          14,
        ),
        border: Border.all(
          color:
              Colors.grey.shade200,
        ),
      ),
      child: SwitchListTile(
        contentPadding:
            EdgeInsets.zero,
        value: _isActive,
        onChanged: _isSaving
            ? null
            : (value) {
                setState(() {
                  _isActive =
                      value;
                });
              },
        title: const Text(
          'Book Active',
          style: TextStyle(
            fontWeight:
                FontWeight.w600,
          ),
        ),
        subtitle: Text(
          _isActive
              ? 'Visible in the book shop'
              : 'Hidden from the book shop',
        ),
        activeThumbColor:
            const Color(
          0xFF4F46E5,
        ),
      ),
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(
    String title,
  ) {
    return Text(
      title,
      style:
          const TextStyle(
        fontSize: 17,
        fontWeight:
            FontWeight.bold,
        color:
            Color(0xFF1E1B4B),
      ),
    );
  }

  // ============================================================
  // TEXT FIELD
  // ============================================================

  Widget _buildTextField({
    required TextEditingController
        controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_isSaving,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: (value) {
        if (value == null ||
            value.trim().isEmpty) {
          return '$label is required';
        }

        if (label == 'Price') {
          final price =
              double.tryParse(
            value.trim(),
          );

          if (price == null ||
              price < 0) {
            return 'Enter a valid price';
          }
        }

        if (label == 'Stock') {
          final stock =
              int.tryParse(
            value.trim(),
          );

          if (stock == null ||
              stock < 0) {
            return 'Enter a valid stock';
          }
        }

        return null;
      },
      decoration:
          InputDecoration(
        labelText: label,
        prefixIcon:
            Icon(icon),
        filled: true,
        fillColor:
            Colors.white,
        border:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            13,
          ),
          borderSide:
              BorderSide.none,
        ),
        enabledBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            13,
          ),
          borderSide:
              BorderSide(
            color:
                Colors.grey.shade200,
          ),
        ),
        focusedBorder:
            OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(
            13,
          ),
          borderSide:
              const BorderSide(
            color:
                Color(0xFF4F46E5),
            width: 1.5,
          ),
        ),
      ),
    );
  }
}