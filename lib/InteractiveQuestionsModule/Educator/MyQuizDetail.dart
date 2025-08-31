import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'StudentResult.dart';

class MyQuizDetail extends StatefulWidget {
  final String quizId;
  final String subject;

  const MyQuizDetail({
    super.key,
    required this.quizId,
    required this.subject,
  });

  @override
  State<MyQuizDetail> createState() => _MyQuizDetailState();
}

class _MyQuizDetailState extends State<MyQuizDetail> with SingleTickerProviderStateMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Map<String, dynamic> _quizData = {};
  List<Map<String, dynamic>> _attempts = [];
  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _questionStats = [];
  bool _isLoading = true;

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadQuizData();
  }

  @override
  void dispose() {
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
      }

      // Load questions
      final questionsSnapshot = await quizDoc.reference
          .collection('questions')
          .orderBy('questionNumber')
          .get();

      _questions = questionsSnapshot.docs
          .map((doc) => {...doc.data(), 'id': doc.id})
          .toList();

      // Load attempts
      final attemptsSnapshot = await quizDoc.reference
          .collection('attempts')
          .orderBy('timestamp', descending: true)
          .get();

      // Group attempts by student
      Map<String, List<Map<String, dynamic>>> studentAttempts = {};

      for (var attemptDoc in attemptsSnapshot.docs) {
        final attemptData = {...attemptDoc.data(), 'attemptId': attemptDoc.id};
        final userId = attemptData['userId'];

        if (!studentAttempts.containsKey(userId)) {
          studentAttempts[userId] = [];
        }
        studentAttempts[userId]!.add(attemptData);
      }

      _attempts = [];
      for (String userId in studentAttempts.keys) {
        final userAttempts = studentAttempts[userId]!;

        // Get student data
        final studentData = await _getStudentData(userId);

        // Sort attempts by timestamp (latest first)
        userAttempts.sort((a, b) {
          final aTime = a['timestamp'] as Timestamp?;
          final bTime = b['timestamp'] as Timestamp?;
          if (aTime == null || bTime == null) return 0;
          return bTime.compareTo(aTime);
        });

        // Calculate best score and average score
        double bestScore = 0;
        double totalScore = 0;
        for (var attempt in userAttempts) {
          final score = attempt['score'] ?? 0.0;
          totalScore += score;
          if (score > bestScore) bestScore = score;
        }
        double averageScore = totalScore / userAttempts.length;

        _attempts.add({
          'userId': userId,
          'studentData': studentData,
          'attempts': userAttempts,
          'attemptCount': userAttempts.length,
          'bestScore': bestScore,
          'averageScore': averageScore,
          'latestAttempt': userAttempts.first,
          'firstAttempt': userAttempts.last,
        });
      }

      // Sort by latest attempt timestamp
      _attempts.sort((a, b) {
        final aTime = a['latestAttempt']['timestamp'] as Timestamp?;
        final bTime = b['latestAttempt']['timestamp'] as Timestamp?;
        if (aTime == null || bTime == null) return 0;
        return bTime.compareTo(aTime);
      });

      // Calculate question statistics using all attempts
      _calculateQuestionStats();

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

  Future<Map<String, dynamic>> _getStudentData(String userId) async {
    try {
      final studentQuery = await _firestore
          .collection('students')
          .where('uid', isEqualTo: userId)
          .limit(1)
          .get();

      if (studentQuery.docs.isNotEmpty) {
        return studentQuery.docs.first.data();
      }
    } catch (e) {
      print('Error fetching student data: $e');
    }
    return {};
  }

  void _calculateQuestionStats() {
    _questionStats = [];

    for (int i = 0; i < _questions.length; i++) {
      final question = _questions[i];
      int correctCount = 0;
      int totalAnswered = 0;

      // Handle both old and new answer formats
      final correctAnswerIndices = question['correctAnswerIndices'] != null
          ? Set<int>.from(question['correctAnswerIndices'])
          : {question['correctAnswerIndex'] ?? 0};

      // Iterate through all attempts from all students
      for (var studentGroup in _attempts) {
        final studentAttempts = studentGroup['attempts'] as List<Map<String, dynamic>>;

        for (var attempt in studentAttempts) {
          final answers = attempt['answers'];
          if (answers != null) {
            Set<int> userAnswers = {};

            // Handle new storage format (Map<String, List<int>>)
            if (answers is Map && answers.containsKey('question_$i')) {
              userAnswers = Set<int>.from(answers['question_$i'] ?? []);
              totalAnswered++;
            }
            // Handle old array format for backward compatibility
            else if (answers is List && i < answers.length) {
              totalAnswered++;

              if (answers[i] is List) {
                // New format: multiple answers stored as list
                userAnswers = Set<int>.from(answers[i]);
              } else if (answers[i] is int) {
                // Old format: single answer stored as int
                userAnswers = {answers[i]};
              } else if (answers[i] != null) {
                // Handle other potential formats
                userAnswers = {int.parse(answers[i].toString())};
              }
            }

            // Check if user answers match correct answers exactly
            if (userAnswers.isNotEmpty &&
                userAnswers.length == correctAnswerIndices.length &&
                userAnswers.every((answer) => correctAnswerIndices.contains(answer))) {
              correctCount++;
            }
          }
        }
      }

      _questionStats.add({
        'questionNumber': i + 1,
        'questionText': question['questionText'],
        'correctCount': correctCount,
        'totalAnswered': totalAnswered,
        'correctPercentage': totalAnswered > 0 ? (correctCount / totalAnswered * 100).round() : 0,
        'options': question['options'],
        'correctAnswerIndices': correctAnswerIndices,
        'isMultipleChoice': question['isMultipleChoice'] ?? false,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Map<String, String> subjectDisplayNames = {
      'BM': 'Bahasa Melayu',
      'BI': 'English',
      'Math': 'Mathematics',
      'SJ': 'Sejarah',
      'SC': 'Science',
    };

    final Map<String, Color> _subjectColors = {
      'BM': Colors.purple,
      'BI': Colors.blue,
      'Math': Colors.orange,
      'SJ': Colors.green,
      'SC': Colors.red,
    };

    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: const Text(
            'Quiz Details',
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
                'Loading quiz details...',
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
          'My Quiz Details',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        bottom: TabBar(
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white.withOpacity(0.7),
          indicatorColor: Colors.white,
          controller: _tabController,
          tabs: const [
            Tab(text: 'Student Attempts', icon: Icon(Icons.people)),
            Tab(text: 'Question Statistics', icon: Icon(Icons.analytics)),
          ],
        ),
      ),
      body: Column(
        children: [
          // Quiz Info Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  spreadRadius: 1,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _quizData['quizTitle'] ?? 'Untitled Quiz',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.folder, size: 16, color: Colors.grey[600]),
                              const SizedBox(width: 4),
                              Text(
                                'Chapter: ${_quizData['quizChapter'] ?? 'N/A'}',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          Row(
                            children: [
                              if (_quizData['quizLevel'] != null) ...[
                                Icon(Icons.signal_cellular_alt, size: 16, color: Colors.grey[600]),
                                const SizedBox(width: 4),
                                Text(
                                  'Level ${_quizData['quizLevel']}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: _subjectColors[widget.subject] ?? Colors.grey,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        subjectDisplayNames[widget.subject] ?? widget.subject,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const SizedBox(width: 12),
                    _buildInfoCard(
                      icon: Icons.quiz,
                      label: 'Total Questions\n',
                      value: '${_questions.length}',
                      color: Colors.blue,
                    ),
                    const SizedBox(width: 12),
                    _buildInfoCard(
                      icon: Icons.people,
                      label: 'Total Student Attempts',
                      value: '${_attempts.length}',
                      color: Colors.green,
                    ),
                    const SizedBox(width: 12),
                    _buildInfoCard(
                      icon: _calculateAverageScore() == 0
                          ? Icons.remove
                          :_calculateAverageScore() == 50
                          ? Icons.trending_flat
                          : _calculateAverageScore() > 50
                          ? Icons.trending_up
                          : Icons.trending_down,
                      label: 'Total Average Score',
                      value: '${_calculateAverageScore()}%',
                      color: Colors.orange,
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildAttemptsTab(),
                _buildStatisticsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 28, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: color,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttemptsTab() {
    if (_attempts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 20),
            Text(
              'No attempts yet',
              style: TextStyle(
                fontSize: 22,
                color: Colors.grey[600],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Students haven\'t taken this quiz yet',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _attempts.length,
      itemBuilder: (context, index) {
        final studentGroup = _attempts[index];
        final studentData = studentGroup['studentData'] ?? {};
        final studentName = studentData['userName'] ?? 'Unknown Student';
        final studentImage = studentData['userPicture'] ?? '';
        final attemptCount = studentGroup['attemptCount'] ?? 0;
        final bestScore = studentGroup['bestScore'] ?? 0.0;
        final averageScore = studentGroup['averageScore'] ?? 0.0;
        final latestAttempt = studentGroup['latestAttempt'];
        final timestamp = latestAttempt['timestamp'] as Timestamp?;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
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
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => StudentResultPage(
                      studentData: studentData,
                      attempts: studentGroup['attempts'],
                      questions: _questions,
                      quizTitle: _quizData['quizTitle'] ?? 'Quiz',
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    // Student Avatar
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: _getScoreColor(bestScore).withOpacity(0.1),
                      backgroundImage: studentImage.isNotEmpty
                          ? MemoryImage(base64Decode(studentImage))
                          : null,
                    ),

                    const SizedBox(width: 16),
                    // Student Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            studentName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Attempt Count Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.blue[100],
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$attemptCount attempt${attemptCount > 1 ? 's' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[700],
                              ),
                            ),
                          ),

                          const SizedBox(height: 8),

                          // Scores Row
                          Row(
                            children: [
                              Icon(Icons.emoji_events, size: 16, color: Colors.green[600]),
                              const SizedBox(width: 4),
                              Text(
                                'Best Score: ${bestScore.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.green[600],
                                ),
                              ),
                            ],
                          ),

                          Row(
                            children: [
                              Icon(Icons.analytics, size: 16, color: Colors.orange[600]),
                              const SizedBox(width: 4),
                              Text(
                                'Average Score: ${averageScore.toStringAsFixed(1)}%',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.orange[600],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 4),

                          // Latest Attempt Time
                          if (timestamp != null)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                                    const SizedBox(width: 4),
                                    Text(
                                      _formatDate(timestamp.toDate()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[500],
                                      ),
                                    ),

                                    SizedBox(width: 9,),

                                    Icon(Icons.access_time, size: 14, color: Colors.grey[500]),
                                    const SizedBox(width: 4),
                                    Text(
                                      _formatTime(timestamp.toDate()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Arrow Icon
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: Colors.grey[400],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatisticsTab() {
    if (_questionStats.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.analytics_outlined, size: 80, color: Colors.grey[400]),
            const SizedBox(height: 20),
            Text(
              'No statistics available',
              style: TextStyle(
                fontSize: 22,
                color: Colors.grey[600],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Statistics will appear after students take the quiz',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: _questionStats.length,
      itemBuilder: (context, index) {
        final stat = _questionStats[index];
        final questionNumber = stat['questionNumber'];
        final questionText = stat['questionText'];
        final correctCount = stat['correctCount'];
        final totalAnswered = stat['totalAnswered'];
        final correctPercentage = stat['correctPercentage'];
        final options = List<String>.from(stat['options']);
        final correctAnswerIndices = Set<int>.from(stat['correctAnswerIndices']);
        final isMultipleChoice = stat['isMultipleChoice'] ?? false;

        return Container(
          margin: const EdgeInsets.only(bottom: 20),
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
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Question Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.indigo[600],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Q$questionNumber',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (isMultipleChoice)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange[100],
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.orange[300]!),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_box, size: 12, color: Colors.orange[700]),
                            const SizedBox(width: 4),
                            Text(
                              'Multiple Choice Question',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.orange[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Question Text
                Text(
                  questionText,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),

                // Correct Answers Display
                Text(
                  'Correct Answers:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.green[700],
                  ),
                ),
                const SizedBox(height: 8),
                ...correctAnswerIndices.map((index) => Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green[200]!),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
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
                          index < options.length ? options[index] : 'Invalid option',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.green[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                )).toList(),

                const SizedBox(height: 16),

                // Statistics
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.green[100]!, Colors.green[50]!],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green[200]!),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Total Correct Count:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green[600],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '$correctCount',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.green[700],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'out of $totalAnswered questions',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green[500],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.blue[100]!, Colors.blue[50]!],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue[200]!),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Total Success Rate:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.blue[600],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '$correctPercentage%',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[700],
                              ),
                            ),
                            const SizedBox(height: 11),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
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

  Color _getScoreColor(double score) {
    if (score >= 90) return Colors.green[600]!;
    if (score >= 80) return Colors.blue[600]!;
    if (score >= 70) return Colors.orange[600]!;
    if (score >= 60) return Colors.amber[700]!;
    return Colors.red[600]!;
  }

  int _calculateAverageScore() {
    if (_attempts.isEmpty) return 0;

    double totalScore = 0;
    int totalAttempts = 0;

    for (var studentGroup in _attempts) {
      final studentAttempts = studentGroup['attempts'] as List<Map<String, dynamic>>;
      for (var attempt in studentAttempts) {
        totalScore += attempt['score'] ?? 0.0;
        totalAttempts++;
      }
    }

    return totalAttempts > 0 ? (totalScore / totalAttempts).round() : 0;
  }

}