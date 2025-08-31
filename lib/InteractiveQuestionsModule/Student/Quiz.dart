import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/QuizDetail.dart';
import 'package:learnly/NoteManagement/Student/NoteList.dart';
import 'package:learnly/extensions/context_extension.dart';

import '../../Education Forum/EducationForum.dart' show EducationForum;
import '../../NoteManagement/EducatorNoteManagement.dart' show EducatorNoteManagement;
import '../../ProfilePage/Profile.dart' show ProfilePage;
import 'StudentSummary.dart' show StudentSummaryPage;

class QuizListPage extends StatefulWidget {
  const QuizListPage({super.key});

  @override
  State<QuizListPage> createState() => _QuizListPageState();
}

class _QuizListPageState extends State<QuizListPage> {
  String _selectedSubject = 'All';
  String _selectedLevel = 'All';
  final List<String> _subjects = ['All', 'BM', 'BI', 'Math', 'SJ', 'SC'];
  final List<String> _levels = ['All', 'Level 1', 'Level 2', 'Level 3', 'Level 4', 'Level 5'];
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

  // Search controller
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Expanded state for filters
  bool _isSubjectFilterExpanded = false;
  bool _isLevelFilterExpanded = false;

  Future<Map<String, dynamic>> _getEducatorData(String educatorId) async {
    try {
      final educatorDoc = await FirebaseFirestore.instance
          .collection('educators')
          .where('uid', isEqualTo: educatorId)
          .limit(1)
          .get();
      return educatorDoc.docs.isNotEmpty ? educatorDoc.docs.first.data() : {};
    } catch (e) {
      print('Error fetching educator data: $e');
      return {};
    }
  }

  Stream<List<Map<String, dynamic>>> _getQuizzesStream() {
    final subjects = _selectedSubject == 'All'
        ? ['BM', 'BI', 'Math', 'SJ', 'SC']
        : [_selectedSubject];

    return FirebaseFirestore.instance
        .collection('quiz')
        .snapshots()
        .asyncMap((snapshot) async {
      List<Map<String, dynamic>> allQuizzes = [];

      for (String subject in subjects) {
        try {
          final quizSnapshot = await FirebaseFirestore.instance
              .collection('quiz')
              .doc(subject)
              .collection('quizzes')
              .get();

          for (var doc in quizSnapshot.docs) {
            final data = doc.data();
            data['subject'] = subject;
            data['documentId'] = doc.id;

            // Apply level filter
            if (_selectedLevel != 'All') {
              final levelNumber = int.tryParse(_selectedLevel.split(' ')[1]) ?? 0;
              final quizLevel = data['quizLevel'] ?? 0;
              if (quizLevel != levelNumber) {
                continue; // Skip this quiz if level doesn't match
              }
            }

            // Apply search filter
            if (_searchQuery.isNotEmpty) {
              final query = _searchQuery.toLowerCase();
              final title = (data['quizTitle'] ?? '').toString().toLowerCase();
              final chapter = (data['quizChapter'] ?? '').toString().toLowerCase();

              if (!title.contains(query) && !chapter.contains(query)) {
                continue; // Skip this quiz if it doesn't match search
              }
            }

            allQuizzes.add(data);
          }
        } catch (e) {
          print('Error fetching quizzes for $subject: $e');
        }
      }

      allQuizzes.sort((a, b) {
        final aTime = a['createdTime'] as Timestamp?;
        final bTime = b['createdTime'] as Timestamp?;

        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;

        return bTime.compareTo(aTime);
      });

      return allQuizzes;
    });
  }

  Color _getLevelColor(int level) {
    switch (level) {
      case 1:
        return Colors.green;
      case 2:
        return Colors.blue;
      case 3:
        return Colors.purple;
      case 4:
        return Colors.orange;
      case 5:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          context.localizations.availablequizzes,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        automaticallyImplyLeading: false,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.pie_chart, color: Colors.white,),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => StudentSummaryPage()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.indigo[600],
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                  });
                },
                decoration: InputDecoration(
                  hintText: context.localizations.searchquiz,
                  hintStyle: TextStyle(color: Colors.grey[400]),
                  prefixIcon: Icon(Icons.search, color: Colors.indigo[600]),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                    icon: Icon(Icons.clear, color: Colors.grey[400]),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                        _searchQuery = '';
                      });
                    },
                  )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                ),
              ),
            ),
          ),
          // Filter Section
          Container(
            decoration: BoxDecoration(
              color: Colors.indigo[600],
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Subject Filter Header
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isSubjectFilterExpanded = !_isSubjectFilterExpanded;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.book,
                                color: Colors.white,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                context.localizations.filtersubjectquiz,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  subjectDisplayNames[_selectedSubject] ?? _selectedSubject,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          AnimatedRotation(
                            duration: const Duration(milliseconds: 300),
                            turns: _isSubjectFilterExpanded ? 0.5 : 0,
                            child: Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Subject Filter Options (Expandable)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: _isSubjectFilterExpanded ? 50 : 0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: _isSubjectFilterExpanded ? 1.0 : 0.0,
                      child: _isSubjectFilterExpanded
                          ? Container(
                        margin: const EdgeInsets.only(top: 5),
                        height: 40,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _subjects.length,
                          itemBuilder: (context, index) {
                            final subject = _subjects[index];
                            final isSelected = _selectedSubject == subject;

                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: FilterChip(
                                label: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      subjectDisplayNames[subject] ?? subject,
                                      style: TextStyle(
                                        color: isSelected ? Colors.indigo[600] : Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    _selectedSubject = subject;
                                  });
                                },
                                backgroundColor: Colors.indigo[400],
                                selectedColor: Colors.white,
                                checkmarkColor: Colors.indigo[600],
                                side: BorderSide(
                                  color: isSelected ? Colors.white : Colors.indigo[300]!,
                                ),
                              ),
                            );
                          },
                        ),
                      )
                          : const SizedBox.shrink(),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Level Filter Header
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isLevelFilterExpanded = !_isLevelFilterExpanded;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.signal_cellular_alt,
                                color: Colors.white,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                context.localizations.filtersubjectlevel,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _selectedLevel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          AnimatedRotation(
                            duration: const Duration(milliseconds: 300),
                            turns: _isLevelFilterExpanded ? 0.5 : 0,
                            child: Icon(
                              Icons.keyboard_arrow_down,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Level Filter Options (Expandable)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: _isLevelFilterExpanded ? 50 : 0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 300),
                      opacity: _isLevelFilterExpanded ? 1.0 : 0.0,
                      child: _isLevelFilterExpanded
                          ? Container(
                        margin: const EdgeInsets.only(top: 5),
                        height: 40,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _levels.length,
                          itemBuilder: (context, index) {
                            final level = _levels[index];
                            final isSelected = _selectedLevel == level;

                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: FilterChip(
                                label: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (level != 'All') ...[
                                      Icon(
                                        Icons.signal_cellular_alt,
                                        size: 16,
                                        color: isSelected ? Colors.indigo[600] : Colors.white,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Text(
                                      level,
                                      style: TextStyle(
                                        color: isSelected ? Colors.indigo[600] : Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    _selectedLevel = level;
                                  });
                                },
                                backgroundColor: Colors.indigo[400],
                                selectedColor: Colors.white,
                                checkmarkColor: Colors.indigo[600],
                                side: BorderSide(
                                  color: isSelected ? Colors.white : Colors.indigo[300]!,
                                ),
                              ),
                            );
                          },
                        ),
                      )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Quizzes List
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _getQuizzesStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.indigo),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                        const SizedBox(height: 16),
                        Text(
                          'Something went wrong',
                          style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Please try again later',
                          style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(builder: (context) => const QuizListPage()),
                            );
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.indigo[600],
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.quiz_outlined,
                          size: 80,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'No quizzes available',
                          style: TextStyle(
                            fontSize: 22,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _selectedSubject == 'All' && _selectedLevel == 'All'
                              ? 'Check back later for new quizzes!'
                              : _selectedSubject != 'All' && _selectedLevel != 'All'
                              ? 'No quizzes found for $_selectedSubject $_selectedLevel'
                              : _selectedSubject != 'All'
                              ? 'No quizzes found for $_selectedSubject'
                              : 'No quizzes found for $_selectedLevel',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final quizzes = snapshot.data!;
                return ListView.builder(
                  padding: const EdgeInsets.all(20),
                  itemCount: quizzes.length,
                  itemBuilder: (context, index) {
                    final quizData = quizzes[index];
                    final quizId = quizData['documentId'] ?? '';
                    final quizTitle = quizData['quizTitle'] ?? 'Untitled Quiz';
                    final quizChapter = quizData['quizChapter'] ?? 'N/A';
                    final quizLevel = quizData['quizLevel'] ?? 0;
                    final questionCount = quizData['questionCount'] ?? 0;
                    final educatorId = quizData['educatorID'] ?? '';
                    final subject = quizData['subject'] ?? 'Unknown';
                    final createdTime = quizData['createdTime'] as Timestamp?;
                    final lastUpdateTime = quizData['lastUpdateTime'] as Timestamp?;

                    return FutureBuilder<Map<String, dynamic>>(
                      future: _getEducatorData(educatorId),
                      builder: (context, educatorSnapshot) {
                        if (educatorSnapshot.connectionState == ConnectionState.waiting) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 16),
                            elevation: 4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          quizTitle,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Loading educator info...',
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final educatorData = educatorSnapshot.data ?? {};
                        final educatorName = educatorData['userName'] ?? 'Unknown Educator';
                        final educatorImage = educatorData['userPicture'] ?? '';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.white, Colors.grey[50]!],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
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
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                if (quizId.isNotEmpty && subject.isNotEmpty) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => QuizDetailPage(
                                        quizData: quizData,
                                        educatorData: educatorData,
                                      ),
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Invalid quiz data')),
                                  );
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 25,
                                          backgroundImage: educatorImage.isNotEmpty
                                              ? MemoryImage(base64Decode(educatorImage))
                                              : null,
                                          child: educatorImage.isEmpty
                                              ? Icon(
                                            Icons.person,
                                            color: Colors.blue,
                                            size: 28,
                                          )
                                              : null,
                                        ),
                                        const SizedBox(width: 16),

                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                quizTitle,
                                                style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.black87,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),

                                              const SizedBox(height: 4),

                                              Text(

                                                '${context.localizations.quizPostedBy} $educatorName',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.grey[600],
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),

                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                                        const SizedBox(width: 12),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: Colors.grey[200],
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                          child: Text(

                                            '${context.localizations.quizchapter}: $quizChapter',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 16),

                                    Row(
                                      children: [
                                        Icon(Icons.quiz, size: 18, color: Colors.grey[600]),
                                        const SizedBox(width: 6),
                                        Text(
                                          '$questionCount ${context.localizations.quizQuestions}',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[700],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        if (quizLevel > 0) ...[
                                          const SizedBox(width: 20),
                                          Icon(
                                            Icons.signal_cellular_alt,
                                            size: 18,
                                            color: _getLevelColor(quizLevel),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${context.localizations.quizLevel} $quizLevel ',
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: _getLevelColor(quizLevel),
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),

                                    const SizedBox(height: 16),

                                    // Dates Row
                                    Column(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        if (createdTime != null)
                                          Row(
                                            children: [
                                              Icon(Icons.calendar_today, size: 14, color: Colors.grey[500]),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${context.localizations.quizCreateDate} ${_formatDate(createdTime.toDate())} — ${_formatTime(createdTime.toDate())}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[500],
                                                ),
                                              ),
                                            ],
                                          ),

                                        const SizedBox(height: 12),

                                        if (lastUpdateTime != null)
                                          Row(
                                            children: [
                                              Icon(Icons.update, size: 14, color: Colors.grey[500]),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${context.localizations.quizUpdateDate} ${_formatDate(lastUpdateTime.toDate())} — ${_formatTime(lastUpdateTime.toDate())}',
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
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),

      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border(
            top: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.description),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => NoteListPage()),
                );
              },
              tooltip: context.localizations.materials,
            ),
            IconButton(
              icon: const Icon(Icons.quiz),
              color: Colors.blue,
              onPressed: () {},
              tooltip: context.localizations.quiz,
            ),
            IconButton(
              icon: const Icon(Icons.forum),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => EducationForum()),
                );
              },
              tooltip: context.localizations.forum,
            ),
            IconButton(
              icon: const Icon(Icons.person),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => ProfilePage()),
                );
              },
              tooltip: context.localizations.profile,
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