import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/Leaderboard.dart';

import 'MyResult.dart';

class TakeQuizPage extends StatefulWidget {
  final String quizId;
  final String subject;

  const TakeQuizPage({super.key, required this.quizId, required this.subject});

  @override
  State<TakeQuizPage> createState() => _TakeQuizPageState();
}

class _TakeQuizPageState extends State<TakeQuizPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<QuizQuestion> _questions = [];
  List<Set<int>> _selectedAnswers = []; // Changed to support multiple selections
  Map<String, dynamic> _quizData = {};
  bool _isLoading = true;
  bool _isSubmitted = false;
  int _currentQuestionIndex = 0;
  double _percentageCorrect = 0.0;
  int _pointsEarned = 0;
  bool _hasAnswered = false; // Track if user has answered current question

  @override
  void initState() {
    super.initState();
    _loadQuiz();
  }

  Future<void> _loadQuiz() async {
    setState(() => _isLoading = true);
    try {
      print('Loading quiz with ID: ${widget.quizId} from subject: ${widget.subject}');

      final quizDoc = await _firestore
          .collection('quiz')
          .doc(widget.subject)
          .collection('quizzes')
          .doc(widget.quizId)
          .get();

      if (!quizDoc.exists) {
        print('No quiz found with ID: ${widget.quizId}');
        setState(() => _isLoading = false);
        return;
      }

      _quizData = quizDoc.data() ?? {};
      print('Quiz data loaded: $_quizData');

      final questionsSnapshot = await quizDoc.reference
          .collection('questions')
          .orderBy('questionNumber')
          .get();

      print('Found ${questionsSnapshot.docs.length} questions');

      _questions = questionsSnapshot.docs.map((doc) {
        final data = doc.data();
        return QuizQuestion(
          questionText: data['questionText'] ?? '',
          options: List<String>.from(data['options'] ?? []),
          correctAnswerIndices: data['correctAnswerIndices'] != null
              ? Set<int>.from(data['correctAnswerIndices'])
              : {data['correctAnswerIndex'] ?? 0}, // Fallback for old single-answer format
          explanation: data['explanation'] ?? '',
          isMultipleChoice: data['isMultipleChoice'] ?? false,
        );
      }).toList();

      _selectedAnswers = List.generate(_questions.length, (index) => <int>{}.toSet()); // Initialize with empty sets properly

      print('Questions loaded successfully');
    } catch (e) {
      print('Error loading quiz: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading quiz: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _selectAnswer(int optionIndex) {
    if (_isSubmitted) return;

    setState(() {
      final currentQuestion = _questions[_currentQuestionIndex];

      if (currentQuestion.isMultipleChoice) {
        // For multiple choice questions, toggle selection
        if (_selectedAnswers[_currentQuestionIndex].contains(optionIndex)) {
          _selectedAnswers[_currentQuestionIndex].remove(optionIndex);
        } else {
          _selectedAnswers[_currentQuestionIndex].add(optionIndex);
        }
      } else {
        // For single choice questions, replace selection
        _selectedAnswers[_currentQuestionIndex] = {optionIndex};
      }

      _hasAnswered = _selectedAnswers[_currentQuestionIndex].isNotEmpty;
    });
  }

  void _showExplanation() {
    if (!_hasAnswered) return;

    final currentQuestion = _questions[_currentQuestionIndex];
    final userAnswers = _selectedAnswers[_currentQuestionIndex];
    final correctAnswers = currentQuestion.correctAnswerIndices;
    final isCorrect = userAnswers.length == correctAnswers.length &&
        userAnswers.every((answer) => correctAnswers.contains(answer));

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                isCorrect ? Icons.check_circle : Icons.cancel,
                color: isCorrect ? Colors.green : Colors.red,
                size: 28,
              ),
              const SizedBox(width: 8),
              Text(
                isCorrect ? 'Correct!' : 'Wrong Answer',
                style: TextStyle(
                  color: isCorrect ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isCorrect) ...[
                  const Text(
                    'Correct Answers:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...correctAnswers.map((index) => Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.green[600],
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Center(
                            child: Text(
                              String.fromCharCode(65 + index),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            currentQuestion.options[index],
                            style: const TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )).toList(),
                  const SizedBox(height: 16),
                ],
                const Text(
                  'Answer Explanation:',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Text(
                    currentQuestion.explanation,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            Center(
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 50, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  // Move to next question after dialog is closed
                  _moveToNextQuestion();
                },
                child: const Text(
                  'Continue',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            )
          ],
        );
      },
    );
  }

  void _nextQuestion() {
    if (!_hasAnswered) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an answer before proceeding'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Show explanation first
    _showExplanation();
  }

  void _moveToNextQuestion() {
    if (_currentQuestionIndex < _questions.length - 1) {
      setState(() {
        _currentQuestionIndex++;
        _hasAnswered = _selectedAnswers[_currentQuestionIndex].isNotEmpty;
      });
    } else {
      _submitQuiz();
    }
  }

  void _previousQuestion() {
    if (_currentQuestionIndex > 0) {
      setState(() {
        _currentQuestionIndex--;
        _hasAnswered = _selectedAnswers[_currentQuestionIndex].isNotEmpty;
      });
    }
  }

  void _submitQuiz() {
    _calculateScore();
    _updateAttemptAndPoints();
    setState(() {
      _isSubmitted = true;
    });
  }

  void _calculateScore() {
    int correctCount = 0;
    for (int i = 0; i < _questions.length; i++) {
      final userAnswers = _selectedAnswers[i];
      final correctAnswers = _questions[i].correctAnswerIndices;

      // Check if user answers match correct answers exactly
      if (userAnswers.length == correctAnswers.length &&
          userAnswers.every((answer) => correctAnswers.contains(answer))) {
        correctCount++;
      }
    }

    setState(() {
      _percentageCorrect = _questions.isNotEmpty
          ? (correctCount / _questions.length) * 100
          : 0.0;
      _pointsEarned = _percentageCorrect.round();
    });
  }

  Future<void> _updateAttemptAndPoints() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      // Convert answers to a completely flat structure for Firestore
      Map<String, dynamic> answersForStorage = {};
      for (int i = 0; i < _selectedAnswers.length; i++) {
        // Store each question's answers as a simple list under a string key
        answersForStorage['question_$i'] = _selectedAnswers[i].toList();
      }

      await _firestore
          .collection('quiz')
          .doc(widget.subject)
          .collection('quizzes')
          .doc(widget.quizId)
          .collection('attempts')
          .add({
        'userId': user.uid,
        'userEmail': user.email,
        'score': _percentageCorrect,
        'pointsEarned': _pointsEarned,
        'answers': answersForStorage, // Store as Map<String, List<int>> instead of nested arrays
        'answerCount': _selectedAnswers.length, // Store count for reconstruction
        'timestamp': FieldValue.serverTimestamp(),
        'completed': true,
      });

      await _firestore
          .collection('quiz')
          .doc(widget.subject)
          .collection('quizzes')
          .doc(widget.quizId)
          .update({
        'totalAttempts': FieldValue.increment(1),
      });

      final studentQuery = await _firestore
          .collection('students')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      if (studentQuery.docs.isNotEmpty) {
        final studentDoc = studentQuery.docs.first;
        await studentDoc.reference.update({
          'totalPoint': FieldValue.increment(_pointsEarned),
          'lastQuizAttempt': FieldValue.serverTimestamp(),
        });

        print('Points updated: $_pointsEarned added to student total');
      }

      print('Quiz attempt and points saved successfully');
    } catch (e) {
      print('Error saving quiz attempt: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving quiz attempt: $e')),
        );
      }
    }
  }

  void _retakeQuiz() {
    setState(() {
      _selectedAnswers = List.generate(_questions.length, (index) => <int>{}.toSet());
      _currentQuestionIndex = 0;
      _isSubmitted = false;
      _percentageCorrect = 0.0;
      _pointsEarned = 0;
      _hasAnswered = false;
    });
  }

  Color _getGradeColor(double percentage) {
    if (percentage >= 70) return Colors.green;
    if (percentage >= 50) return Colors.orange;
    return Colors.red;
  }

  String _getGradeText(double percentage) {
    if (percentage >= 100) return 'Perfect!';
    if (percentage >= 70) return 'Excellent';
    if (percentage >= 50) return 'Good Job!';
    return 'Keep Trying!';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text(
            'Loading Quiz...',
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
                'Preparing your quiz...',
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

    if (_questions.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: const Text(
            'Quiz Not Found',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.red[600],
          elevation: 0,
          centerTitle: true,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 80, color: Colors.red),
              SizedBox(height: 20),
              Text(
                'Quiz not found',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'No questions available for this quiz.',
                style: TextStyle(fontSize: 16, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (_isSubmitted) {
      final gradeColor = _getGradeColor(_percentageCorrect);
      final gradeText = _getGradeText(_percentageCorrect);

      return Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            _quizData['quizTitle'] ?? 'Quiz Complete',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.indigo[600],
          elevation: 0,
          centerTitle: true,

          actions: [
            // Add My Result button
            IconButton(
              onPressed: () async {
                final user = _auth.currentUser;
                if (user != null) {
                  // Get student info
                  final studentQuery = await _firestore
                      .collection('students')
                      .where('uid', isEqualTo: user.uid)
                      .limit(1)
                      .get();

                  String studentName = 'Student';
                  String studentEmail = user.email ?? '';

                  if (studentQuery.docs.isNotEmpty) {
                    final studentData = studentQuery.docs.first.data();
                    studentName = studentData['userName'] ?? 'Student';
                  }

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MyResultPage(
                        questions: _questions,
                        selectedAnswers: _selectedAnswers,
                        percentageCorrect: _percentageCorrect,
                        pointsEarned: _pointsEarned,
                        quizTitle: _quizData['quizTitle'] ?? 'Quiz',
                        studentName: studentName,
                        studentEmail: studentEmail,
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.assignment, color: Colors.white),
              tooltip: 'My Result',
            ),
          ],

        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.1),
                        spreadRadius: 1,
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 80,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Quiz Completed!',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        gradeText,
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 30),

                      // Score Display
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [gradeColor.withOpacity(0.1), gradeColor.withOpacity(0.05)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: gradeColor.withOpacity(0.3)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${_percentageCorrect.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: gradeColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Your Score',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[700],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.star, color: gradeColor, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Points Earned: $_pointsEarned / 100',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: gradeColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      Text(
                        'You answered ${_selectedAnswers.asMap().entries.where((entry) {
                          final userAnswers = entry.value;
                          final correctAnswers = _questions[entry.key].correctAnswerIndices;
                          return userAnswers.length == correctAnswers.length &&
                              userAnswers.every((answer) => correctAnswers.contains(answer));
                        }).length} out of ${_questions.length} questions correctly.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 40),

                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _retakeQuiz,
                        icon: const Icon(Icons.refresh, color: Colors.white,),
                        label: const Text('Retake Quiz'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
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
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.home, color: Colors.white,),
                        label: const Text('Back to Home'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo[600],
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
              ],
            ),
          ),
        ),
      );
    }

    final currentQuestion = _questions[_currentQuestionIndex];
    final progress = (_currentQuestionIndex + 1) / _questions.length;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          _quizData['quizTitle'] ?? 'Quiz',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6.0),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white.withOpacity(0.3),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 6,
            ),
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Progress Info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question ${_currentQuestionIndex + 1} of ${_questions.length}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.indigo[100],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${(progress * 100).toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Question Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.1),
                    spreadRadius: 1,
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                currentQuestion.questionText,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                  color: Colors.black87,
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Options
            Expanded(
              child: ListView.builder(
                itemCount: currentQuestion.options.length,
                itemBuilder: (context, index) {
                  final isSelected = _selectedAnswers[_currentQuestionIndex].contains(index);
                  final optionLabel = String.fromCharCode(65 + index);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.05),
                          spreadRadius: 1,
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: isSelected ? Colors.indigo[50] : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _selectAnswer(index),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? Colors.indigo[300]! : Colors.grey[200]!,
                              width: 2,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  shape: currentQuestion.isMultipleChoice
                                      ? BoxShape.rectangle
                                      : BoxShape.rectangle,
                                  borderRadius: currentQuestion.isMultipleChoice
                                      ? BorderRadius.circular(8)
                                      : BorderRadius.circular(8),
                                  color: isSelected ? Colors.indigo[600] : Colors.grey[200],
                                ),
                                child: Center(
                                  child: isSelected
                                      ? Icon(
                                    currentQuestion.isMultipleChoice
                                        ? Icons.check
                                        : Icons.check,
                                    color: Colors.white,
                                    size: 20,
                                  )
                                      : Text(
                                    optionLabel,
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Text(
                                  currentQuestion.options[index],
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: isSelected ? Colors.indigo[700] : Colors.black87,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Multiple choice instruction
            if (currentQuestion.isMultipleChoice)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange[700], size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This question has multiple correct answers. Select all that apply.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.orange[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 20),

            // Navigation Buttons
            Row(
              children: [
                Expanded(
                  flex: _currentQuestionIndex > 0 ? 1 : 2,
                  child: ElevatedButton.icon(
                    onPressed: _hasAnswered ? _nextQuestion : null,
                    label: Text(
                      _currentQuestionIndex == _questions.length - 1
                          ? 'Submit Quiz'
                          : 'Next',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _hasAnswered ? Colors.green[600] : Colors.grey[400],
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
          ],
        ),
      ),
    );
  }
}

class QuizQuestion {
  final String questionText;
  final List<String> options;
  final Set<int> correctAnswerIndices; // Changed to support multiple correct answers
  final String explanation;
  final bool isMultipleChoice; // Added to indicate if question has multiple correct answers

  QuizQuestion({
    required this.questionText,
    required this.options,
    required this.correctAnswerIndices,
    required this.explanation,
    this.isMultipleChoice = false,
  });
}