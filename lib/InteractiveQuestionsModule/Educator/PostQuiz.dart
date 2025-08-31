import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PostQuizPage extends StatefulWidget {
  const PostQuizPage({super.key});

  @override
  State<PostQuizPage> createState() => _PostQuizPageState();
}

class _PostQuizPageState extends State<PostQuizPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Quiz details
  final List<String> _subjects = ['Bahasa Melayu', 'English', 'Mathematics', 'History', 'Science'];
  final List<int> _levels = [1, 2, 3, 4, 5];
  String? _selectedSubject;
  int? _selectedLevel;
  final TextEditingController _chapterController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();

  int _questionCount = 1;

  // Questions state
  List<QuizQuestion> _questions = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Initialize with one empty question
    _questions.add(QuizQuestion(
      questionText: '',
      options: ['', ''],
      correctAnswerIndices: {0}, // Changed to Set for multiple answers
      explanation: '',
    ));
  }

  @override
  void dispose() {
    _chapterController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _updateQuestionCount(int newCount) {
    setState(() {
      _questionCount = newCount;

      // Adjust questions list size
      if (_questions.length < newCount) {
        // Add new questions
        while (_questions.length < newCount) {
          _questions.add(QuizQuestion(
            questionText: '',
            options: ['', ''],
            correctAnswerIndices: {0}, // Changed to Set for multiple answers
            explanation: '',
          ));
        }
      } else if (_questions.length > newCount) {
        // Remove extra questions
        _questions = _questions.sublist(0, newCount);
      }
    });
  }

  void _addOption(int questionIndex) {
    setState(() {
      _questions[questionIndex].options.add('');
    });
  }

  void _removeOption(int questionIndex, int optionIndex) {
    if (_questions[questionIndex].options.length > 2) {
      setState(() {
        _questions[questionIndex].options.removeAt(optionIndex);
        // Remove this option from correct answers if it was selected
        _questions[questionIndex].correctAnswerIndices.remove(optionIndex);
        // Adjust all indices greater than the removed option
        Set<int> adjustedIndices = {};
        for (int index in _questions[questionIndex].correctAnswerIndices) {
          if (index > optionIndex) {
            adjustedIndices.add(index - 1);
          } else {
            adjustedIndices.add(index);
          }
        }
        _questions[questionIndex].correctAnswerIndices = adjustedIndices;

        // Ensure at least one correct answer exists
        if (_questions[questionIndex].correctAnswerIndices.isEmpty) {
          _questions[questionIndex].correctAnswerIndices.add(0);
        }
      });
    }
  }

  void _toggleCorrectAnswer(int questionIndex, int optionIndex) {
    setState(() {
      if (_questions[questionIndex].correctAnswerIndices.contains(optionIndex)) {
        // Don't allow removing the last correct answer
        if (_questions[questionIndex].correctAnswerIndices.length > 1) {
          _questions[questionIndex].correctAnswerIndices.remove(optionIndex);
        }
      } else {
        _questions[questionIndex].correctAnswerIndices.add(optionIndex);
      }
    });
  }

  Future<void> _publishQuiz() async {
    // Validation
    if (_selectedSubject == null ||
        _selectedLevel == null ||
        _chapterController.text.isEmpty ||
        _titleController.text.isEmpty) {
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

    final user = _auth.currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);

    try {
      // Use a batch write to ensure all operations succeed or fail together
      final batch = _firestore.batch();

      // Map subject names to collection names
      String collectionSubject = _selectedSubject!;
      switch (_selectedSubject!) {
        case 'Bahasa Melayu':
          collectionSubject = 'BM';
          break;
        case 'English':
          collectionSubject = 'BI';
          break;
        case 'Mathematics':
          collectionSubject = 'Math';
          break;
        case 'History':
          collectionSubject = 'SJ';
          break;
        case 'Science':
          collectionSubject = 'SC';
          break;
      }

      // Create quiz document
      final quizRef = _firestore
          .collection('quiz')
          .doc(collectionSubject)
          .collection('quizzes')
          .doc();

      batch.set(quizRef, {
        'quizID': quizRef.id,
        'educatorID': user.uid,
        'quizTitle': _titleController.text.trim(),
        'quizChapter': _chapterController.text.trim(),
        'quizLevel': _selectedLevel!,
        'subject': collectionSubject,
        'createdTime': FieldValue.serverTimestamp(),
        'lastUpdateTime': FieldValue.serverTimestamp(),
        'totalAttempts': 0,
        'questionCount': _questionCount,
      });

      // Add questions to subcollection
      for (var i = 0; i < _questions.length; i++) {
        final question = _questions[i];
        final questionRef = quizRef.collection('questions').doc('Q${i + 1}');
        batch.set(questionRef, {
          'questionText': question.questionText.trim(),
          'options': question.options.map((o) => o.trim()).toList(),
          'correctAnswerIndices': question.correctAnswerIndices.toList(), // Changed to support multiple answers
          'explanation': question.explanation.trim(),
          'questionNumber': i + 1,
          'isMultipleChoice': question.correctAnswerIndices.length > 1, // Flag to indicate multiple correct answers
        });
      }

      // Update educator's quiz count
      final educatorQuery = await _firestore
          .collection('educators')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      if (educatorQuery.docs.isNotEmpty) {
        final educatorRef = educatorQuery.docs.first.reference;
        batch.update(educatorRef, {
          'quizPostedCount': FieldValue.increment(1),
        });
      }

      // Commit the batch
      await batch.commit();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Quiz published successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error publishing quiz: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Create Interactive Quiz',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(5.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quiz Details Section
            Container(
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
                      Icon(
                        Icons.quiz,
                        color: Colors.indigo[600],
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Quiz Details',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Subject and Level Row
                  Column(
                    children: [
                      DropdownButtonFormField<String>(
                          value: _selectedSubject,
                          decoration: InputDecoration(
                            labelText: 'Subject',
                            prefixIcon: Icon(Icons.book, color: Colors.indigo[600]),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            filled: true,
                            fillColor: Colors.grey[50],
                          ),
                          items: _subjects.map((subject) {
                            return DropdownMenuItem(
                              value: subject,
                              child: Text(subject),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedSubject = value;
                            });
                          },
                        ),

                      const SizedBox(height: 16),

                      // Level Dropdown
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
                          items: _levels.map((level) {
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

                  const SizedBox(height: 16),

                  // Chapter Field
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

                  // Title Field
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
                  const SizedBox(height: 20),

                  // Number of Questions
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.indigo[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.indigo[200]!),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Number of questions:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),

                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(25),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.grey.withOpacity(0.1),
                                spreadRadius: 1,
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: Icon(Icons.remove, color: Colors.indigo[600]),
                                onPressed: _questionCount > 1
                                    ? () => _updateQuestionCount(_questionCount - 1)
                                    : null,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Text(
                                  '$_questionCount',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.indigo[600],
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.add, color: Colors.indigo[600]),
                                onPressed: () => _updateQuestionCount(_questionCount + 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Questions Section
            if (_questions.isNotEmpty)
              ...List.generate(_questions.length, (index) {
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
                          hintText: 'Type your question here...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
                            'Answer Options',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '(Select all correct answers)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Options
                      ...question.options.asMap().entries.map((entry) {
                        final optIndex = entry.key;
                        final option = entry.value;
                        final optionLabel = String.fromCharCode(65 + optIndex); // A, B, C, D
                        final isCorrect = question.correctAnswerIndices.contains(optIndex);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isCorrect ? Colors.green[50] : Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isCorrect ? Colors.green[300]! : Colors.grey[300]!,
                              width: 2,
                            ),
                          ),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => _toggleCorrectAnswer(index, optIndex),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isCorrect ? Colors.green[600] : Colors.grey[300],
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Center(
                                    child: isCorrect
                                        ? const Icon(Icons.check, color: Colors.white, size: 20)
                                        : Text(
                                      optionLabel,
                                      style: const TextStyle(
                                        color: Colors.black87,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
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
                              if (question.options.length > 2)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () => _removeOption(index, optIndex),
                                ),
                            ],
                          ),
                        );
                      }).toList(),

                      // Add New Option Button
                      if (question.options.length < 6)
                        Container(
                          width: double.infinity,
                          child: TextButton.icon(
                            icon: Icon(Icons.add_circle_outline, color: Colors.indigo[600]),
                            label: Text(
                              'Add new option',
                              style: TextStyle(color: Colors.indigo[600]),
                            ),
                            onPressed: () => _addOption(index),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(color: Colors.indigo[300]!),
                              ),
                            ),
                          ),
                        ),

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
              }),

            const SizedBox(height: 32),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.cancel_outlined,
                      color: Colors.white70,
                    ),
                    label: const Text('Cancel'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _publishQuiz,
                    icon: _isLoading
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Icon(Icons.publish, color: Colors.white70),

                    label: Text(_isLoading ? 'Creating...' : 'Create Quiz'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

class QuizQuestion {
  String questionText;
  List<String> options;
  Set<int> correctAnswerIndices; // Changed from single int to Set<int> for multiple correct answers
  String explanation;

  QuizQuestion({
    required this.questionText,
    required this.options,
    required this.correctAnswerIndices,
    required this.explanation,
  });
}