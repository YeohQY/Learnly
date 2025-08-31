import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'StudentQuizHistory.dart' show HistoryAttempts;

class StudentSummaryPage extends StatefulWidget {
  const StudentSummaryPage({super.key});

  @override
  State<StudentSummaryPage> createState() => _StudentSummaryPageState();
}

class _StudentSummaryPageState extends State<StudentSummaryPage>
    with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late TabController _tabController;
  bool _isLoading = true;

  // Data variables
  Map<String, SubjectStats> _subjectStats = {};
  int _totalQuizzesTaken = 0;
  double _overallAverage = 0.0;
  int _totalPoints = 0;
  List<QuizAttempt> _allAttempts = [];
  Map<String, dynamic> _studentData = {};
  String _selectedSubjectFilter = 'All';
  List<QuizAttempt> _getFilteredAttempts() {
    if (_selectedSubjectFilter == 'All') {
      return _allAttempts;
    }
    return _allAttempts
        .where((attempt) => attempt.subject == _selectedSubjectFilter)
        .toList();
  }

  // Subject display names and colors
  final Map<String, String> _subjectDisplayNames = {
    'BM': 'Bahasa Melayu',
    'BI': 'English',
    'Math': 'Mathematics',
    'SJ': 'History',
    'SC': 'Science',
  };

  final Map<String, Color> _subjectColors = {
    'BM': Colors.purple,
    'BI': Colors.blue,
    'Math': Colors.orange,
    'SJ': Colors.green,
    'SC': Colors.red,
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadStudentData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadStudentData() async {
    setState(() => _isLoading = true);

    try {
      final user = _auth.currentUser;
      if (user == null) {
        return;
      }

      print('Loading data for user: ${user.uid}');

      // Get student data
      final studentQuery =
          await _firestore
              .collection('students')
              .where('uid', isEqualTo: user.uid)
              .limit(1)
              .get();

      if (studentQuery.docs.isNotEmpty) {
        _studentData = studentQuery.docs.first.data();
        _totalPoints = _studentData['totalPoint'] ?? 0;
        print('Student data loaded: $_studentData');
      }

      // Load quiz attempts from all subjects
      final subjects = ['BM', 'BI', 'Math', 'SJ', 'SC'];
      List<QuizAttempt> allAttempts = [];
      Map<String, SubjectStats> subjectStats = {};

      for (String subject in subjects) {
        print('Checking subject: $subject');

        subjectStats[subject] = SubjectStats(
          subject: subject,
          attemptCount: 0,
          totalScore: 0,
          highestScore: 0,
          lowestScore: 100,
        );

        try {
          // Get all quizzes for this subject
          final quizzesSnapshot =
              await _firestore
                  .collection('quiz')
                  .doc(subject)
                  .collection('quizzes')
                  .get();

          print('Found ${quizzesSnapshot.docs.length} quizzes in $subject');

          // For each quiz, get user's attempts
          for (var quizDoc in quizzesSnapshot.docs) {
            try {
              final attemptsSnapshot =
                  await quizDoc.reference
                      .collection('attempts')
                      .where('userId', isEqualTo: user.uid)
                      .get();

              print(
                'Found ${attemptsSnapshot.docs.length} attempts for quiz ${quizDoc.id} in $subject',
              );

              for (var attemptDoc in attemptsSnapshot.docs) {
                final attemptData = attemptDoc.data();
                final quizData = quizDoc.data();

                // Ensure we have valid data
                final score = attemptData['score']?.toDouble() ?? 0.0;
                final pointsEarned = attemptData['pointsEarned'] ?? 0;
                final timestamp = attemptData['timestamp'] as Timestamp?;

                if (timestamp != null) {
                  final attempt = QuizAttempt(
                    quizTitle: quizData['quizTitle'] ?? 'Unknown Quiz',
                    quizChapter: quizData['quizChapter'] ?? 'Unknown Chapter',
                    quizLevel: quizData['quizLevel'] ?? 'Unknown Level',
                    subject: subject,
                    score: score,
                    pointsEarned: pointsEarned,
                    timestamp: timestamp,
                    quizId: quizDoc.id, // Added
                    attemptId: attemptDoc.id, // Added
                  );

                  allAttempts.add(attempt);

                  // Update subject stats
                  subjectStats[subject]!.attemptCount++;
                  subjectStats[subject]!.totalScore += score;

                  if (score > subjectStats[subject]!.highestScore) {
                    subjectStats[subject]!.highestScore = score;
                  }
                  if (score < subjectStats[subject]!.lowestScore) {
                    subjectStats[subject]!.lowestScore = score;
                  }
                }
              }
            } catch (e) {
              print('Error loading attempts for quiz in $subject: $e');
            }
          }
        } catch (e) {
          print('Error loading quizzes for subject $subject: $e');
        }

        // Calculate average for each subject
        if (subjectStats[subject]!.attemptCount > 0) {
          subjectStats[subject]!.averageScore =
              subjectStats[subject]!.totalScore /
              subjectStats[subject]!.attemptCount;
        } else {
          subjectStats[subject]!.lowestScore = 0;
        }
      }

      // Sort attempts by timestamp
      allAttempts.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      // Calculate overall statistics
      _totalQuizzesTaken = allAttempts.length;
      print('Total quizzes taken: $_totalQuizzesTaken');

      if (_totalQuizzesTaken > 0) {
        double totalScore = allAttempts.fold(
          0.0,
          (sum, attempt) => sum + attempt.score,
        );
        _overallAverage = totalScore / _totalQuizzesTaken;
      }

      // Debug: Print subject stats
      subjectStats.forEach((subject, stats) {
        print(
          '$subject: ${stats.attemptCount} attempts, avg: ${stats.averageScore}',
        );
      });

      setState(() {
        _subjectStats = subjectStats;
        _allAttempts = allAttempts.toList(); // Show all attempts
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading student data: $e');
      setState(() => _isLoading = false);
    }
  }

  void _showQuizAttemptsBySubject() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Quiz Attempts by Subject',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
          ),
          content: Container(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _subjectStats.entries.map((entry) {
                  final subject = entry.key;
                  final stats = entry.value;
                  final displayName = _subjectDisplayNames[subject] ?? subject;
                  final color = _subjectColors[subject] ?? Colors.grey;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: color.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${stats.attemptCount} attempts',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAverageScoresBySubject() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Average Scores by Subject',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
          ),
          content: Container(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _subjectStats.entries
                    .where((entry) => entry.value.attemptCount > 0)
                    .map((entry) {
                  final subject = entry.key;
                  final stats = entry.value;
                  final displayName = _subjectDisplayNames[subject] ?? subject;
                  final color = _subjectColors[subject] ?? Colors.grey;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),  // Light background using subject color
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: color.withOpacity(0.3),  // Border using subject color
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                // Subject icon with color
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 16,
                                        color: Colors.black,
                                      ),
                                    ),
                                    Text(
                                      '${stats.attemptCount} attempts',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Text(
                              '${stats.averageScore.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: stats.averageScore / 100,
                            backgroundColor: color.withOpacity(0.2),
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                            minHeight: 8,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }



  @override
  Widget build(BuildContext context) {
    if (_auth.currentUser == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              const Text('No user logged in', style: TextStyle(fontSize: 18)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Go Back'),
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
          'My Quiz Summary',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'Overview', icon: Icon(Icons.pie_chart, size: 20)),
            Tab(text: 'Details', icon: Icon(Icons.analytics, size: 20)),
            Tab(text: 'History', icon: Icon(Icons.history, size: 20)),
          ],
        ),
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewTab(),
                  _buildDetailsTab(),
                  _buildHistoryTab(),
                ],
              ),
    );
  }

  Widget _buildOverviewTab() {
    final hasAttempts = _subjectStats.values.any((stats) => stats.attemptCount > 0);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          _buildStatCard(
            title: 'Total Quizzes Taken:',
            value: _totalQuizzesTaken.toString(),
            icon: Icons.quiz,
            color: Colors.blue,
            onTap: _showQuizAttemptsBySubject,
          ),
          const SizedBox(height: 12),

          // Total Average Score
          _buildStatCard(
            title: 'Total Average Score:',
            value: '${_overallAverage.toStringAsFixed(1)}%',
            icon: Icons.percent,
            color: Colors.green,
            onTap: _showAverageScoresBySubject,
          ),
          const SizedBox(height: 12),

          // Total Points
          _buildStatCard(
            title: 'Total Points Earned:',
            value: _totalPoints.toString(),
            icon: Icons.emoji_events,
            color: Colors.orange,
          ),

          const SizedBox(height: 24),

          if (hasAttempts) ...[
            Text(
              'Attempted Subjects',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _subjectStats.entries
                  .where((entry) => entry.value.attemptCount > 0)
                  .map((entry) {
                final subject = entry.key;
                final stats = entry.value;
                final displayName = _subjectDisplayNames[subject] ?? subject;
                final color = _subjectColors[subject] ?? Colors.grey;

                return Chip(
                  backgroundColor: color.withOpacity(0.1),
                  label: Text(
                    '$displayName  — ${stats.attemptCount}',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: BorderSide(color: color.withOpacity(0.3)),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],

          // Pie Chart
          const Text(
            'Quiz Attempt Distribution by Subject',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),

          const SizedBox(height: 16),
          _buildPieChart(),
          const SizedBox(height: 24),

          // Performance Summary
          _buildPerformanceSummary(),
        ],
      ),
    );
  }

  Widget _buildDetailsTab() {
    final activeSubjects =
        _subjectStats.values.where((stats) => stats.attemptCount > 0).toList();

    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Subject Detail Performance',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
        // Content Area
        Expanded(
          child:
              activeSubjects.isEmpty
                  ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.analytics,
                          size: 80,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No quiz attempts yet',
                          style: TextStyle(fontSize: 18, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                  : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children:
                        activeSubjects
                            .map((stats) => _buildSubjectDetailCard(stats))
                            .toList(),
                  ),
        ),
      ],
    );
  }

  // Replace your existing _buildHistoryTab() method with this updated version:
  Widget _buildHistoryTab() {
    final filteredAttempts = _getFilteredAttempts();

    return Column(
      children: [
        // Header and Filter (Always visible)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Quiz Attempt History',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              DropdownButton<String>(
                value: _selectedSubjectFilter,
                icon: const Icon(Icons.filter_list),
                onChanged: (String? newValue) {
                  setState(() {
                    _selectedSubjectFilter = newValue!;
                  });
                },
                items: [
                  const DropdownMenuItem<String>(
                    value: 'All',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(width: 12, height: 12),
                        SizedBox(width: 8),
                        Text('All Subject'),
                      ],
                    ),
                  ),
                  ...['BM', 'BI', 'Math', 'SJ', 'SC'].map((subject) {
                    return DropdownMenuItem<String>(
                      value: subject,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(_subjectDisplayNames[subject] ?? subject),
                        ],
                      ),
                    );
                  }).toList(),
                ],
              ),
            ],
          ),
        ),
        // Content Area
        Expanded(
          child:
              filteredAttempts.isEmpty
                  ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.history, size: 80, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          _selectedSubjectFilter == 'All'
                              ? 'No quiz attempts yet'
                              : 'No quiz attempts for ${_subjectDisplayNames[_selectedSubjectFilter] ?? _selectedSubjectFilter}',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.grey[600],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                  : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: filteredAttempts.length,
                    itemBuilder: (context, index) {
                      final attempt = filteredAttempts[index];
                      return _buildAttemptCard(attempt);
                    },
                  ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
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
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                if (onTap != null)
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Colors.grey[400],
                  ),
              ],
            ),
            const SizedBox(height: 12),

            Row(
              children: [

                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),

                SizedBox(width: 12,),

                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildPieChart() {
    final activeSubjects =
        _subjectStats.entries
            .where((entry) => entry.value.attemptCount > 0)
            .toList();

    if (activeSubjects.isEmpty) {
      return Container(
        height: 300,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.pie_chart_outline, size: 60, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                'No quiz data available',
                style: TextStyle(fontSize: 16, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: 3,
                sections:
                    activeSubjects.map((entry) {
                      final percentage =
                          (entry.value.attemptCount / _totalQuizzesTaken) * 100;
                      return PieChartSectionData(
                        color: _subjectColors[entry.key] ?? Colors.grey,
                        value: entry.value.attemptCount.toDouble(),
                        title: '${percentage.toStringAsFixed(0)}%',
                        titleStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        radius: 90,
                      );
                    }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            flex: 2,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children:
                  activeSubjects.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: _subjectColors[entry.key] ?? Colors.grey,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _subjectDisplayNames[entry.key] ?? entry.key,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerformanceSummary() {
    final activeSubjects =
        _subjectStats.values.where((stats) => stats.attemptCount > 0).toList();

    if (activeSubjects.isEmpty) {
      return Container();
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Performance Insights',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          ...activeSubjects.map((stats) {
            final subjectName =
                _subjectDisplayNames[stats.subject] ?? stats.subject;
            String feedback;

            if (stats.averageScore >= 90) {
              feedback = '🌟 Wow! You’re a $subjectName superstar!';
            } else if (stats.averageScore >= 70) {
              feedback = '👍 You’re doing great in $subjectName — keep it up!';
            } else if (stats.averageScore >= 50) {
              feedback =
                  '📚 Your $subjectName skills are improving — keep practicing!';
            } else {
              feedback =
                  '💪 Don’t give up on $subjectName — more practice on it!';
            }

            // Set text color based on subject
            Color textColor = Colors.black87;
            switch (stats.subject) {
              case 'BM':
                textColor = Colors.purple;
                break;
              case 'BI':
                textColor = Colors.blue;
                break;
              case 'Math':
                textColor = Colors.orange;
                break;
              case 'SJ': // Assuming SJ is History
                textColor = Colors.green;
                break;
              case 'SC': // Science remains unchanged, using red as per original
                textColor = Colors.red;
                break;
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      feedback,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildSubjectDetailCard(SubjectStats stats) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ExpansionTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: (_subjectColors[stats.subject] ?? Colors.grey).withOpacity(
              0.1,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              stats.subject,
              style: TextStyle(
                color: _subjectColors[stats.subject] ?? Colors.grey,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        title: Text(
          _subjectDisplayNames[stats.subject] ?? stats.subject,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        subtitle: Text(
          '${stats.attemptCount} Attempts • Avg Score: ${stats.averageScore.toStringAsFixed(1)}%',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow(
                  'Total Attempts',
                  stats.attemptCount.toString(),
                ),
                _buildDetailRow(
                  'Best Score',
                  '${stats.highestScore.toStringAsFixed(1)}%',
                ),
                _buildDetailRow(
                  'Average Score',
                  '${stats.averageScore.toStringAsFixed(1)}%',
                ),
                _buildDetailRow(
                  'Lowest Score',
                  '${stats.lowestScore.toStringAsFixed(1)}%',
                ),
                const SizedBox(height: 12),
                // Score Progress Bar
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Average Performance',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: stats.averageScore / 100,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _getScoreColor(stats.averageScore),
                      ),
                      minHeight: 8,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildAttemptCard(QuizAttempt attempt) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (context) => HistoryAttempts(
                  quizId: attempt.quizId,
                  subject: attempt.subject,
                  attemptId: attempt.attemptId,
                  quizTitle: attempt.quizTitle,
                  score: attempt.score,
                  pointsEarned: attempt.pointsEarned,
                ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: (_subjectColors[attempt.subject] ?? Colors.grey).withOpacity(0.2),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: (_subjectColors[attempt.subject] ?? Colors.grey).withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: (_subjectColors[attempt.subject] ?? Colors.grey).withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Center(
                child: Text(
                  attempt.subject,
                  style: TextStyle(
                    color: _subjectColors[attempt.subject] ?? Colors.grey,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attempt.quizTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Chapter: ${attempt.quizChapter}',
                    style: TextStyle(color: Colors.grey[500], fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Level: ${attempt.quizLevel}',
                    style: TextStyle(color: Colors.grey[500], fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Date: ', style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                          Text(
                            DateFormat(
                              'd/M/yyyy',
                            ).format(attempt.timestamp.toDate()),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Time: ', style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                          ),
                          Text(
                            DateFormat(
                              'hh:mm a',
                            ).format(attempt.timestamp.toDate()),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${attempt.score.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _getScoreColor(attempt.score),
                  ),
                ),
                Text(
                  '+${attempt.pointsEarned} points',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _getScoreColor(double score) {
    if (score >= 70) return Colors.green;
    if (score >= 50) return Colors.orange;
    return Colors.red;
  }
}

class SubjectStats {
  final String subject;
  int attemptCount;
  double totalScore;
  double averageScore;
  double highestScore;
  double lowestScore;

  SubjectStats({
    required this.subject,
    this.attemptCount = 0,
    this.totalScore = 0,
    this.averageScore = 0,
    this.highestScore = 0,
    this.lowestScore = 100,
  });
}

class QuizAttempt {
  final String quizTitle;
  final String quizChapter;
  final int quizLevel;
  final String subject;
  final double score;
  final int pointsEarned;
  final Timestamp timestamp;
  final String quizId; // Added
  final String attemptId; // Added

  QuizAttempt({
    required this.quizTitle,
    required this.quizChapter,
    required this.quizLevel,
    required this.subject,
    required this.score,
    required this.pointsEarned,
    required this.timestamp,
    required this.quizId,
    required this.attemptId,
  });
}
