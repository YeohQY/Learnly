import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NoteDetailEditPage extends StatefulWidget {
  final Map<String, dynamic> materialData;

  const NoteDetailEditPage({super.key, required this.materialData});

  @override
  State<NoteDetailEditPage> createState() => _NoteDetailEditPageState();
}

class _NoteDetailEditPageState extends State<NoteDetailEditPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late TextEditingController _titleController;
  late TextEditingController _chapterController;
  late TextEditingController _descriptionController;

  bool _isLoading = false;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.materialData['materialTitle'] ?? '',
    );
    _chapterController = TextEditingController(
      text: widget.materialData['materialChapter'] ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.materialData['materialDescription'] ?? '',
    );

    _titleController.addListener(_onFieldChanged);
    _chapterController.addListener(_onFieldChanged);
    _descriptionController.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _chapterController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    final hasChanges =
        _titleController.text != (widget.materialData['materialTitle'] ?? '') ||
        _chapterController.text !=
            (widget.materialData['materialChapter'] ?? '') ||
        _descriptionController.text !=
            (widget.materialData['materialDescription'] ?? '');

    if (hasChanges != _hasChanges) {
      setState(() {
        _hasChanges = hasChanges;
      });
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  Future<void> _showDeleteConfirmation() async {
    final result = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: Colors.white,
            title: Row(
              children: [
                Icon(Icons.warning, color: Colors.red[600]),
                const SizedBox(width: 8),
                const Text('Delete Material'),
              ],
            ),
            content: Text(
              'Are you sure you want to delete this learning material? This action cannot be undone.',
              style: TextStyle(color: Colors.red),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Delete'),
              ),
            ],
          ),
    );

    if (result == true) {
      await _deleteMaterial();
    }
  }

  Future<void> _deleteMaterial() async {
    setState(() => _isLoading = true);

    try {
      final subject = widget.materialData['materialSubject'];
      final chapter = widget.materialData['materialChapter'];
      final materialId = widget.materialData['materialId'];

      // Delete the document from Firestore
      await _firestore
          .collection('LearningMaterials')
          .doc(subject)
          .collection(chapter)
          .doc(materialId)
          .delete();

      // Update educator's material count
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final educatorQuery =
            await _firestore
                .collection('educators')
                .where('uid', isEqualTo: user.uid)
                .limit(1)
                .get();

        if (educatorQuery.docs.isNotEmpty) {
          await educatorQuery.docs.first.reference.update({
            'materialsPostedCount': FieldValue.increment(-1),
          });
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Material deleted successfully'),
          backgroundColor: Colors.green,
        ),
      );

      // Navigate back with deletion flag
      Navigator.pop(context, 'deleted');
    } catch (e) {
      print('Error deleting material: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting material: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveChanges() async {
    // Validation
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Title cannot be empty'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_chapterController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chapter cannot be empty'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Description cannot be empty'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final oldChapter = widget.materialData['materialChapter'];
      final newChapter = _chapterController.text.trim();
      final subject = widget.materialData['materialSubject'];
      final materialId = widget.materialData['materialId'];

      // Check if chapter has changed
      if (oldChapter != newChapter) {
        // Need to move document to new chapter collection

        // Get the old document
        final oldDocRef = _firestore
            .collection('LearningMaterials')
            .doc(subject)
            .collection(oldChapter)
            .doc(materialId);

        final oldDoc = await oldDocRef.get();

        if (oldDoc.exists) {
          // Create new document in new chapter
          final newDocRef = _firestore
              .collection('LearningMaterials')
              .doc(subject)
              .collection(newChapter)
              .doc(materialId);

          // Copy all data with updated fields
          final updatedData = {
            ...oldDoc.data()!,
            'materialTitle': _titleController.text.trim(),
            'materialChapter': newChapter,
            'materialDescription': _descriptionController.text.trim(),
            'lastUpdateDate': FieldValue.serverTimestamp(),
          };

          await newDocRef.set(updatedData);

          // Delete old document
          await oldDocRef.delete();

          // Update chapters list
          final subjectRef = _firestore
              .collection('LearningMaterials')
              .doc(subject);
          final subjectSnap = await subjectRef.get();
          List<String> chapters =
              subjectSnap.exists
                  ? List<String>.from(subjectSnap.data()!['chapters'] ?? [])
                  : [];

          if (!chapters.contains(newChapter)) {
            chapters.add(newChapter);
            await subjectRef.set({
              'chapters': chapters,
            }, SetOptions(merge: true));
          }
        }
      } else {
        // Just update the existing document
        await _firestore
            .collection('LearningMaterials')
            .doc(subject)
            .collection(oldChapter)
            .doc(materialId)
            .update({
              'materialTitle': _titleController.text.trim(),
              'materialDescription': _descriptionController.text.trim(),
              'lastUpdateDate': FieldValue.serverTimestamp(),
            });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Material updated successfully'),
          backgroundColor: Colors.green,
        ),
      );

      // Navigate back with success flag
      Navigator.pop(context, true);
    } catch (e) {
      print('Error updating material: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating material: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<bool> _onWillPop() async {
    if (!_hasChanges) return true;

    final result = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            backgroundColor: Colors.white,
            title: const Text('Unsaved Changes'),
            content: const Text(
              'You have unsaved changes. Do you want to discard them?',
              style: TextStyle(
                color: Colors.red,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
                child: const Text('Discard'),
              ),
            ],
          ),
    );

    return result ?? false;
  }

  Widget _buildInfoCard(String title, String value, IconData icon) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Colors.grey[600]),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final material = widget.materialData;
    final files = material['files'] as List<dynamic>? ?? [];

    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: const Text(
            'Edit Material Details',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.indigo[600],
          elevation: 0,
          centerTitle: true,
          actions: [
            IconButton(
              onPressed: _isLoading ? null : _showDeleteConfirmation,
              icon: const Icon(Icons.delete, color: Colors.white),
              tooltip: 'Delete Material',
            ),
          ],
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Material Info Section
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.indigo[600],
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Material Information',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Read-only information cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoCard(
                          'Subject',
                          material['materialSubject'] ?? 'Unknown',
                          Icons.book,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoCard(
                          'Total Views',
                          '${material['totalViews'] ?? 0}',
                          Icons.visibility,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildInfoCard(
                          'Files',
                          '${files.length} file${files.length != 1 ? 's' : ''}',
                          Icons.attach_file,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Card(
                    color: Colors.white,
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  size: 16,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Created at: ${_formatDate(material['postedDate'].toDate())} — ${_formatTime(material['postedDate'].toDate())}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                ),
                              ],
                            ),

                            SizedBox(height: 10),

                            Row(
                              children: [
                                Icon(Icons.update, size: 16, color: Colors.grey[600]),
                                const SizedBox(width: 4),
                                Text(
                                  'Latest Updated: ${_formatDate(material['lastUpdateDate'].toDate())} — ${_formatTime(material['lastUpdateDate'].toDate())}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          ]
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Editable Fields Section
                  Row(
                    children: [
                      Icon(Icons.edit, color: Colors.indigo[600], size: 24),
                      const SizedBox(width: 8),
                      const Text(
                        'Edit Details',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Title Field
                  TextFormField(
                    controller: _titleController,
                    enabled: !_isLoading,
                    decoration: InputDecoration(
                      labelText: 'Material Title',
                      hintText: 'Enter Material Title...',
                      prefixIcon: const Icon(Icons.title, color: Colors.indigo),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    maxLines: 1,
                  ),
                  const SizedBox(height: 16),

                  // Chapter Field
                  TextFormField(
                    controller: _chapterController,
                    enabled: !_isLoading,
                    decoration: InputDecoration(
                      labelText: 'Chapter',
                      hintText: 'Enter Chapter...',
                      prefixIcon: const Icon(
                        Icons.folder,
                        color: Colors.indigo,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    maxLines: 1,
                  ),
                  const SizedBox(height: 16),

                  // Description Field
                  TextFormField(
                    controller: _descriptionController,
                    enabled: !_isLoading,
                    decoration: InputDecoration(
                      labelText: 'Description',
                      hintText: 'Enter Description...',
                      prefixIcon: const Icon(
                        Icons.description,
                        color: Colors.indigo,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      alignLabelWithHint: true,
                    ),
                    maxLines: 5,
                    minLines: 3,
                  ),

                  const SizedBox(height: 24),

                  // Files Preview Section (Read-only)
                  Row(
                    children: [
                      Icon(
                        Icons.attach_file,
                        color: Colors.indigo[600],
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Uploaded Files: ',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (files.isEmpty)
                    Center(
                      child: Text(
                        'No files attached',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: files.length,
                      itemBuilder: (context, index) {
                        final file = files[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(
                              file['type'] == 'image'
                                  ? Icons.image
                                  : file['type'] == 'pdf'
                                  ? Icons.picture_as_pdf
                                  : Icons.video_file,
                              color:
                                  file['type'] == 'image'
                                      ? Colors.green
                                      : file['type'] == 'pdf'
                                      ? Colors.red
                                      : Colors.blue,
                              size: 32,
                            ),
                            title: Text(
                              file['name'] ?? 'Unknown file',
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              'Size: ${((file['size'] ?? 0) / 1024).toStringAsFixed(1)} KB',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                            trailing: Chip(
                              label: Text(
                                file['type']?.toString().toUpperCase() ??
                                    'UNKNOWN',
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor:
                                  file['type'] == 'image'
                                      ? Colors.green[50]
                                      : file['type'] == 'pdf'
                                      ? Colors.red[50]
                                      : Colors.blue[50],
                            ),
                          ),
                        );
                      },
                    ),

                  const SizedBox(height: 24),

                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed:
                          (_isLoading || !_hasChanges) ? null : _saveChanges,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo[600],
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        disabledBackgroundColor: Colors.grey,
                      ),
                      child:
                          _isLoading
                              ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Text('Saving...'),
                                ],
                              )
                              : Text(
                                _hasChanges ? 'Save Changes' : 'No Changes',
                                style: const TextStyle(fontSize: 16),
                              ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
