import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learnly/InteractiveQuestionsModule/Educator/ViewMyEditQuiz.dart';

class EditQuiz extends StatefulWidget {
  final String quizId;
  final String subject;

  const EditQuiz({
    super.key,
    required this.quizId,
    required this.subject,
  });

  @override
  State<EditQuiz> createState() => _EditQuiz();
}

class _EditQuiz extends State<EditQuiz> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Controllers for quiz metadata
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _chapterController = TextEditingController();
  int? _selectedLevel;

  // Quiz data
  Map<String, dynamic> _quizData = {};
  List<QuizQuestion> _questions = [];
  bool _isLoading = true;
  bool _isSaving = false;

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadQuizData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _chapterController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadQuizData() async {
    setState(() => _isLoading = true);

    try {
      // Load quiz data
      final quizDoc = await _firestore
          .collection('quiz')
          .doc(widget.subject)
          .collection('quizzes')
          .doc(widget.quizId)
          .get();

      if (quizDoc.exists) {
        _quizData = quizDoc.data() ?? {};
        _titleController.text = _quizData['quizTitle'] ?? '';
        _chapterController.text = _quizData['quizChapter'] ?? '';
        _selectedLevel = _quizData['quizLevel'];
      }

      // Load questions
      final questionsSnapshot = await quizDoc.reference
          .collection('questions')
          .orderBy('questionNumber')
          .get();

      _questions = questionsSnapshot.docs.map((doc) {
        final data = doc.data();
        return QuizQuestion(
          id: doc.id,
          questionText: data['questionText'] ?? '',
          options: List<String>.from(data['options'] ?? []),
          correctAnswerIndices: Set<int>.from(data['correctAnswerIndices'] ?? [0]),
          explanation: data['explanation'] ?? '',
          questionNumber: data['questionNumber'] ?? 0,
        );
      }).toList();

    } catch (e) {
      print('Error loading quiz data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading quiz data: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveQuizChanges() async {
    // Validation
    if (_titleController.text.isEmpty ||
        _chapterController.text.isEmpty ||
        _selectedLevel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill all quiz details'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Validate questions
    for (int i = 0; i < _questions.length; i++) {
      final question = _questions[i];
      if (question.questionText.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please fill question ${i + 1}'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (question.options.any((o) => o.isEmpty)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please fill all options for question ${i + 1}'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (question.explanation.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please provide answer explanation for question ${i + 1}'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final batch = _firestore.batch();

      // Update quiz metadata
      final quizRef = _firestore
          .collection('quiz')
          .doc(widget.subject)
          .collection('quizzes')
          .doc(widget.quizId);

      batch.update(quizRef, {
        'quizTitle': _titleController.text.trim(),
        'quizChapter': _chapterController.text.trim(),
        'quizLevel': _selectedLevel!,
        'lastUpdateTime': FieldValue.serverTimestamp(),
        'questionCount': _questions.length,
      });

      // Update questions
      for (var question in _questions) {
        final questionRef = quizRef.collection('questions').doc(question.id);
        batch.set(questionRef, {
          'questionText': question.questionText.trim(),
          'options': question.options.map((o) => o.trim()).toList(),
          'correctAnswerIndices': question.correctAnswerIndices.toList(),
          'explanation': question.explanation.trim(),
          'questionNumber': question.questionNumber,
          'isMultipleChoice': question.correctAnswerIndices.length > 1,
        });
      }

      await batch.commit();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Quiz updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, ViewMyEditQuiz());

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating quiz: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteQuiz() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Quiz'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Are you sure you want to delete this quiz?'),
              const SizedBox(height: 8),
              Text(
                'Quiz Title: ${_titleController.text}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'This action cannot be undone. All questions, student statistic and student attempts will be permanently deleted.',
                style: TextStyle(color: Colors.red, fontSize: 14),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() => _isSaving = true);

    try {
      final batch = _firestore.batch();

      final quizRef = _firestore
          .collection('quiz')
          .doc(widget.subject)
          .collection('quizzes')
          .doc(widget.quizId);

      // Delete all questions
      final questionsSnapshot = await quizRef.collection('questions').get();
      for (var doc in questionsSnapshot.docs) {
        batch.delete(doc.reference);
      }

      // Delete all attempts
      final attemptsSnapshot = await quizRef.collection('attempts').get();
      for (var doc in attemptsSnapshot.docs) {
        batch.delete(doc.reference);
      }

      // Delete the quiz itself
      batch.delete(quizRef);

      // Update educator's quiz count
      final user = _auth.currentUser;
      if (user != null) {
        final educatorQuery = await _firestore
            .collection('educators')
            .where('uid', isEqualTo: user.uid)
            .limit(1)
            .get();

        if (educatorQuery.docs.isNotEmpty) {
          final educatorRef = educatorQuery.docs.first.reference;
          batch.update(educatorRef, {
            'quizPostedCount': FieldValue.increment(-1),
          });
        }
      }

      await batch.commit();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Quiz deleted successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.of(context).pop(); // Go back to quiz list

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting quiz: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isSaving = false);
    }
  }



  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: const Text(
            'Edit Quiz',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.indigo[600],
          elevation: 0,
          centerTitle: true,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.indigo),
              ),
              SizedBox(height: 20),
              Text(
                'Loading quiz data...',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Edit Quiz',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _isSaving ? null : _deleteQuiz,
            icon: const Icon(Icons.delete_forever, color: Colors.red),
            tooltip: 'Delete this Quiz',
          ),
        ],
        bottom: TabBar(
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white.withOpacity(0.7),
          indicatorColor: Colors.white,
          controller: _tabController,
          tabs: const [
            Tab(text: 'Quiz Details', icon: Icon(Icons.info)),
            Tab(text: 'Questions', icon: Icon(Icons.quiz)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildQuizDetailsTab(),
          _buildQuestionsTab(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isSaving ? null : _saveQuizChanges,
        backgroundColor: Colors.green[600],
        foregroundColor: Colors.white,
        icon: _isSaving
            ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
          ),
        )
            : const Icon(Icons.save),
        label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
      ),
    );
  }

  Widget _buildQuizDetailsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              spreadRadius: 1,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.edit, color: Colors.indigo[600], size: 24),
                const SizedBox(width: 8),
                const Text(
                  'Edit Quiz Details',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Subject Display (Read-only)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.book, color: Colors.grey[600]),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Subject',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getSubjectDisplayName(widget.subject),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quiz Title
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Quiz Title',
                prefixIcon: Icon(Icons.title, color: Colors.indigo[600]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
            ),
            const SizedBox(height: 16),

            // Chapter
            TextFormField(
              controller: _chapterController,
              decoration: InputDecoration(
                labelText: 'Chapter',
                prefixIcon: Icon(Icons.folder, color: Colors.indigo[600]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
            ),
            const SizedBox(height: 16),

            // Level
            DropdownButtonFormField<int>(
              value: _selectedLevel,
              decoration: InputDecoration(
                labelText: 'Level',
                prefixIcon: Icon(Icons.signal_cellular_alt, color: Colors.indigo[600]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
              items: [1, 2, 3, 4, 5].map((level) {
                return DropdownMenuItem(
                  value: level,
                  child: Text('Level $level'),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedLevel = value;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionsTab() {
    if (_questions.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.quiz_outlined, size: 80, color: Colors.grey),
            SizedBox(height: 20),
            Text(
              'No questions found',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _questions.length,
      itemBuilder: (context, index) {
        final question = _questions[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[200]!),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.indigo[600],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Question ${index + 1}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (question.correctAnswerIndices.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.orange[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange[300]!),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_box, size: 12, color: Colors.orange[700]),
                          const SizedBox(width: 4),
                          Text(
                            'Multiple Answers',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Question Text
              TextFormField(
                initialValue: question.questionText,
                decoration: InputDecoration(
                  labelText: 'Question Text',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
                maxLines: 3,
                onChanged: (value) {
                  setState(() {
                    question.questionText = value;
                  });
                },
              ),
              const SizedBox(height: 20),

              // Options Header
              Row(
                children: [
                  Icon(Icons.list, color: Colors.indigo[600], size: 20),
                  const SizedBox(width: 8),
                  const Text(
                    'Answer Options: ',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Options
              ...question.options.asMap().entries.map((entry) {
                final optIndex = entry.key;
                final option = entry.value;
                final isCorrect = question.correctAnswerIndices.contains(optIndex);

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isCorrect ? Colors.green[50] : Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isCorrect ? Colors.green[500]! : Colors.grey[300]!,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isCorrect ? Colors.green[500] : Colors.grey[400],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          String.fromCharCode(65 + optIndex),
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          initialValue: option,
                          decoration: InputDecoration(
                            hintText: 'Enter answer option...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          onChanged: (value) {
                            setState(() {
                              question.options[optIndex] = value;
                            });
                          },
                        ),
                      ),

                    ],
                  ),
                );
              }).toList(),

              const SizedBox(height: 20),

              // Answer Explanation
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline, color: Colors.amber[700], size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'Answer Explanation',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    initialValue: question.explanation,
                    decoration: InputDecoration(
                      hintText: 'Explain why this is the correct answer...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.amber[50],
                    ),
                    maxLines: 3,
                    onChanged: (value) {
                      setState(() {
                        question.explanation = value;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _getSubjectDisplayName(String subject) {
    switch (subject) {
      case 'BM':
        return 'Bahasa Melayu';
      case 'BI':
        return 'English';
      case 'Math':
        return 'Mathematics';
      case 'SJ':
        return 'Sejarah';
      case 'SC':
        return 'Science';
      default:
        return subject;
    }
  }
}

class QuizQuestion {
  String id;
  String questionText;
  List<String> options;
  Set<int> correctAnswerIndices;
  String explanation;
  int questionNumber;

  QuizQuestion({
    required this.id,
    required this.questionText,
    required this.options,
    required this.correctAnswerIndices,
    required this.explanation,
    required this.questionNumber,
  });
}