import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'MyQuizDetail.dart';

class ViewMyQuiz extends StatefulWidget {
  const ViewMyQuiz({super.key});

  @override
  State<ViewMyQuiz> createState() => _ViewMyQuizState();
}

class _ViewMyQuizState extends State<ViewMyQuiz> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Filter variables
  String _selectedSubject = 'All';
  int _selectedLevel = 0; // 0 means all levels
  final List<String> _subjects = ['BM', 'BI', 'Math', 'SJ', 'SC'];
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

  Stream<List<Map<String, dynamic>>> _getMyQuizzesStream() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    // Get all subjects
    final subjects = ['BM', 'BI', 'Math', 'SJ', 'SC'];

    return _firestore
        .collection('quiz')
        .snapshots()
        .asyncMap((snapshot) async {
      List<Map<String, dynamic>> myQuizzes = [];

      // Get quizzes from all subjects where educatorID matches current user
      for (String subject in subjects) {
        try {
          final quizSnapshot = await _firestore
              .collection('quiz')
              .doc(subject)
              .collection('quizzes')
              .where('educatorID', isEqualTo: user.uid)
              .get();

          for (var doc in quizSnapshot.docs) {
            final data = doc.data();
            data['subject'] = subject;
            data['documentId'] = doc.id;
            myQuizzes.add(data);
          }
        } catch (e) {
          print('Error fetching quizzes for $subject: $e');
        }
      }

      // Sort by createdTime in descending order
      myQuizzes.sort((a, b) {
        final aTime = a['createdTime'] as Timestamp?;
        final bTime = b['createdTime'] as Timestamp?;

        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;

        return bTime.compareTo(aTime);
      });

      return myQuizzes;
    });
  }

  List<Map<String, dynamic>> _filterQuizzes(List<Map<String, dynamic>> quizzes) {
    return quizzes.where((quiz) {
      bool subjectMatch = _selectedSubject == 'All' || quiz['subject'] == _selectedSubject;
      bool levelMatch = _selectedLevel == 0 || quiz['quizLevel'] == _selectedLevel;
      return subjectMatch && levelMatch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'My Quizzes',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _getMyQuizzesStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('Error: ${snapshot.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {}); // Refresh
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final quizzes = snapshot.data!;

          return Column(
            children: [
              // Filter Section
              Container(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Filter Quizzes',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedSubject,
                                isExpanded: true,
                                items: [
                                  const DropdownMenuItem(
                                    value: 'All',
                                    child: Text('All Subjects'),
                                  ),
                                  ..._subjects.map((subject) => DropdownMenuItem(
                                    value: subject,
                                    child: Text(subjectDisplayNames[subject]!),
                                  )),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _selectedSubject = value!;
                                  });
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _selectedLevel,
                                isExpanded: true,
                                items: [
                                  const DropdownMenuItem(
                                    value: 0,
                                    child: Text('All Levels'),
                                  ),
                                  ...List.generate(5, (index) => DropdownMenuItem(
                                    value: index + 1,
                                    child: Text('Level ${index + 1}'),
                                  )),
                                ],
                                onChanged: (value) {
                                  setState(() {
                                    _selectedLevel = value!;
                                  });
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Quiz List
              Expanded(
                child: _filterQuizzes(quizzes).isEmpty
                    ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.quiz_outlined, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text(
                        _selectedSubject == 'All' && _selectedLevel == 0
                            ? 'No quizzes posted yet'
                            : 'No quizzes match the selected filters',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _selectedSubject == 'All' && _selectedLevel == 0
                            ? 'Try creating some quizzes!'
                            : 'Try changing your filters',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                )
                    : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                  itemCount: _filterQuizzes(quizzes).length,
                  itemBuilder: (context, index) {
                    final quiz = _filterQuizzes(quizzes)[index];
                    final quizId = quiz['documentId'] ?? '';
                    final quizTitle = quiz['quizTitle'] ?? 'Untitled Quiz';
                    final quizChapter = quiz['quizChapter'] ?? 'N/A';
                    final quizLevel = quiz['quizLevel'] ?? 0;
                    final questionCount = quiz['questionCount'] ?? 0;
                    final totalAttempts = quiz['totalAttempts'] ?? 0;
                    final subject = quiz['subject'] ?? 'Unknown';
                    final createdTime = quiz['createdTime'] as Timestamp?;
                    final lastUpdateTime = quiz['lastUpdateTime'] as Timestamp?;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12.0),
                      elevation: 3,
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MyQuizDetail(
                                quizId: quizId,
                                subject: subject,
                              ),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header Row
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      quizTitle,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: _subjectColors[subject] ?? Colors.grey,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      subjectDisplayNames[subject] ?? subject,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              Row(
                                children: [
                                  Icon(Icons.folder, size: 16, color: Colors.grey[600]),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Chapter: $quizChapter',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              Row(
                                children: [
                                  Icon(Icons.bar_chart, size: 16, color: Colors.grey[600]),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Level: $quizLevel',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),

                              // Statistics Row
                              Row(
                                children: [
                                  _buildStatCard(
                                    icon: Icons.quiz,
                                    label: 'Total Questions',
                                    value: '$questionCount',
                                    color: Colors.blue,
                                  ),
                                  const SizedBox(width: 12),
                                  _buildStatCard(
                                    icon: Icons.people,
                                    label: 'Total Attempts',
                                    value: '$totalAttempts',
                                    color: Colors.green,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Dates
                              Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  if (createdTime != null)
                                    Row(
                                      children: [
                                        Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Created at: ${_formatDate(createdTime.toDate())} — ${_formatTime(createdTime.toDate())}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[500],
                                          ),
                                        ),
                                      ],
                                    ),

                                  const SizedBox(height: 10),

                                  if (lastUpdateTime != null)
                                    Row(
                                      children: [
                                        Icon(Icons.update, size: 14, color: Colors.grey[500]),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Latest Updated: ${_formatDate(lastUpdateTime.toDate())} — ${_formatTime(lastUpdateTime.toDate())}',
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
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: color,
              ),
            ),
          ],
        ),
      ),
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
}