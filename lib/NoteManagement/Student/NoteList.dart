import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:learnly/InteractiveQuestionsModule/Student/Quiz.dart';
import 'package:learnly/extensions/context_extension.dart';
import 'dart:convert';
import '../../Education Forum/EducationForum.dart';
import '../../ProfilePage/Profile.dart';
import 'BookMarkList.dart';
import 'NoteDetail.dart';

class NoteListPage extends StatefulWidget {
  const NoteListPage({super.key});

  @override
  State<NoteListPage> createState() => _NoteListPageState();
}

class _NoteListPageState extends State<NoteListPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _selectedSubject;
  String? _selectedChapter;
  List<String> _chapters = [];
  bool _isLoading = false;

  // Search controller and query
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Expanded state for filters
  bool _isSubjectFilterExpanded = false;
  bool _isChapterFilterExpanded = false;

  // Cache for educator data
  final Map<String, Map<String, dynamic>> _educatorCache = {};

  final List<String> _subjectOptions = [
    'All Subjects',
    'Bahasa Melayu',
    'English',
    'Mathematics',
    'History',
    'Science',
  ];

  final Map<String, Color> _subjectColors = {
    'Bahasa Melayu': Colors.purple,
    'English': Colors.blue,
    'Mathematics': Colors.orange,
    'History': Colors.green,
    'Science': Colors.red,
  };

  @override
  void initState() {
    super.initState();
    _selectedSubject = 'All Subjects';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _getEducatorData(String educatorId) async {
    // Check cache first
    if (_educatorCache.containsKey(educatorId)) {
      return _educatorCache[educatorId];
    }

    try {
      final educatorQuery = await _firestore
          .collection('educators')
          .where('uid', isEqualTo: educatorId)
          .limit(1)
          .get();

      if (educatorQuery.docs.isNotEmpty) {
        final educatorData = educatorQuery.docs.first.data();
        _educatorCache[educatorId] = educatorData;
        return educatorData;
      }
    } catch (e) {
      print('Error fetching educator data: $e');
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _fetchAllMaterials() async {
    List<Map<String, dynamic>> allMaterials = [];

    try {
      if (_selectedSubject == 'All Subjects') {
        // Fetch from all subjects
        for (String subject in _subjectOptions.where((s) => s != 'All Subjects')) {
          final subjectMaterials = await _fetchSubjectMaterials(subject);
          allMaterials.addAll(subjectMaterials);
        }
      } else {
        // Fetch from selected subject
        allMaterials = await _fetchSubjectMaterials(_selectedSubject!);
      }

      // Apply search filter
      if (_searchQuery.isNotEmpty) {
        allMaterials = allMaterials.where((material) {
          final query = _searchQuery.toLowerCase();
          final title = (material['materialTitle'] ?? '').toString().toLowerCase();
          final chapter = (material['materialChapter'] ?? '').toString().toLowerCase();
          final description = (material['materialDescription'] ?? '').toString().toLowerCase();

          return title.contains(query) ||
              chapter.contains(query) ||
              description.contains(query);
        }).toList();
      }

      // Sort by date (newest first)
      allMaterials.sort((a, b) {
        final aDate = a['postedDate'] as Timestamp?;
        final bDate = b['postedDate'] as Timestamp?;
        if (aDate == null || bDate == null) return 0;
        return bDate.compareTo(aDate);
      });

      return allMaterials;
    } catch (e) {
      print('Error fetching materials: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _fetchSubjectMaterials(String subject) async {
    List<Map<String, dynamic>> materials = [];
    try {
      List<String> chaptersToFetch;
      final subjectRef = _firestore.collection('LearningMaterials').doc(subject);
      final subjectSnap = await subjectRef.get();
      List<String> allChapters = subjectSnap.exists ? List<String>.from(subjectSnap.data()!['chapters'] ?? []) : [];

      if (_selectedChapter == null || _selectedChapter == 'All Chapters') {
        chaptersToFetch = allChapters;
      } else {
        chaptersToFetch = allChapters.contains(_selectedChapter!) ? [_selectedChapter!] : [];
      }

      for (var chapter in chaptersToFetch) {
        final querySnapshot = await subjectRef.collection(chapter).get();
        for (var doc in querySnapshot.docs) {
          final data = doc.data();
          data['documentId'] = doc.id;
          data['subject'] = subject;
          data['chapter'] = chapter;
          materials.add(data);
        }
      }
    } catch (e) {
      print('Error fetching materials from $subject: $e');
    }
    return materials;
  }

  // Updated method to fetch only chapters that actually have materials
  Future<void> _fetchChapters() async {
    if (_selectedSubject == null || _selectedSubject == 'All Subjects') {
      setState(() {
        _chapters = [];
        _selectedChapter = null;
      });
      return;
    }

    setState(() => _isLoading = true);
    try {
      // Get chapters that actually have materials (not just from the subject document)
      Set<String> availableChapters = {};

      final subjectRef = _firestore.collection('LearningMaterials').doc(_selectedSubject);
      final subjectSnap = await subjectRef.get();

      if (subjectSnap.exists) {
        List<String> allChapters = List<String>.from(subjectSnap.data()!['chapters'] ?? []);

        // Check each chapter to see if it has any materials
        for (String chapter in allChapters) {
          try {
            final chapterSnapshot = await subjectRef.collection(chapter).limit(1).get();
            if (chapterSnapshot.docs.isNotEmpty) {
              availableChapters.add(chapter);
            }
          } catch (e) {
            print('Error checking chapter $chapter: $e');
          }
        }
      }

      setState(() {
        if (availableChapters.isNotEmpty) {
          List<String> sortedChapters = availableChapters.toList()..sort();
          _chapters = ['All Chapters', ...sortedChapters];
          _selectedChapter = 'All Chapters';
        } else {
          _chapters = [];
          _selectedChapter = null;
        }
      });
    } catch (e) {
      print('Error fetching chapters: $e');
      setState(() {
        _chapters = [];
        _selectedChapter = null;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _updateChaptersFromMaterials(List<Map<String, dynamic>> materials) {
    if (_selectedSubject == null || _selectedSubject == 'All Subjects') {
      setState(() {
        _chapters = [];
        _selectedChapter = null;
      });
      return;
    }

    // Extract unique chapters from materials for the selected subject
    Set<String> availableChapters = {};

    for (var material in materials) {
      if (material['materialSubject'] == _selectedSubject) {
        String chapter = material['materialChapter'] ?? '';
        if (chapter.isNotEmpty) {
          availableChapters.add(chapter);
        }
      }
    }

    setState(() {
      if (availableChapters.isNotEmpty) {
        List<String> sortedChapters = availableChapters.toList()..sort();
        _chapters = ['All Chapters', ...sortedChapters];

        // Reset chapter selection if current selection is not available
        if (_selectedChapter != null &&
            _selectedChapter != 'All Chapters' &&
            !availableChapters.contains(_selectedChapter)) {
          _selectedChapter = 'All Chapters';
        } else if (_selectedChapter == null) {
          _selectedChapter = 'All Chapters';
        }
      } else {
        _chapters = [];
        _selectedChapter = null;
      }
    });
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

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.library_books_outlined,
            size: 100,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isNotEmpty ? 'No materials found' : 'No materials available',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchQuery.isNotEmpty
                ? 'Try adjusting your search or filters'
                : 'Check back later for new content',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
          if (_searchQuery.isNotEmpty) ...[
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _searchQuery = '';
                });
              },
              icon: const Icon(Icons.clear),
              label: const Text('Clear Search'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo[600],
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEducatorInfo(String educatorId, String educatorName) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _getEducatorData(educatorId),
      builder: (context, snapshot) {
        final educatorData = snapshot.data;
        final profileImageBase64 = educatorData?['userPicture'];
        final name = educatorData?['userName'] ?? educatorName;

        // Decode base64 image if available
        ImageProvider? imageProvider;
        if (profileImageBase64 != null && profileImageBase64.isNotEmpty) {
          try {
            final bytes = base64Decode(profileImageBase64);
            imageProvider = MemoryImage(bytes);
          } catch (e) {
            print('Error decoding profile image: $e');
          }
        }

        return Row(
          children: [
            // Profile image
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey[300],
                image: imageProvider != null
                    ? DecorationImage(
                  image: imageProvider,
                  fit: BoxFit.cover,
                )
                    : null,
              ),
              child: imageProvider == null
                  ? Icon(
                Icons.person,
                size: 20,
                color: Colors.grey[600],
              )
                  : null,
            ),
            const SizedBox(width: 8),
            // Educator name
            Expanded(
              child: Text(
                'Posted by: $name',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Learning Materials',
          style: TextStyle(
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
            icon: const Icon(Icons.bookmark, color: Colors.yellow,),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => BookMarkNotePage(),
                ),
              );
            },
            tooltip: 'View Bookmarks',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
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
                  hintText: 'Search by title, chapter, or description...',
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
                                'Filter by Subject',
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
                                  _selectedSubject ?? 'All Subjects',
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
                          itemCount: _subjectOptions.length,
                          itemBuilder: (context, index) {
                            final subject = _subjectOptions[index];
                            final isSelected = _selectedSubject == subject;

                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: FilterChip(
                                label: Text(
                                  subject,
                                  style: TextStyle(
                                    color: isSelected ? Colors.indigo[600] : Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                selected: isSelected,
                                onSelected: (selected) {
                                  setState(() {
                                    _selectedSubject = subject;
                                    _selectedChapter = null;
                                  });
                                  _fetchChapters(); // This will now only show chapters with materials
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

                  // Chapter Filter (only show if chapters are available)
                  if (_chapters.isNotEmpty) ...[
                    const SizedBox(height: 10),

                    // Chapter Filter Header
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isChapterFilterExpanded = !_isChapterFilterExpanded;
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
                                  Icons.folder,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Filter by Chapter',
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
                                    _selectedChapter ?? 'All Chapters',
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
                              turns: _isChapterFilterExpanded ? 0.5 : 0,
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

                    // Chapter Filter Options (Expandable)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      height: _isChapterFilterExpanded ? 50 : 0,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: _isChapterFilterExpanded ? 1.0 : 0.0,
                        child: _isChapterFilterExpanded
                            ? Container(
                          margin: const EdgeInsets.only(top: 5),
                          height: 40,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: _chapters.length,
                            itemBuilder: (context, index) {
                              final chapter = _chapters[index];
                              final isSelected = _selectedChapter == chapter;

                              return Padding(
                                padding: const EdgeInsets.only(right: 10),
                                child: FilterChip(
                                  label: Text(
                                    chapter,
                                    style: TextStyle(
                                      color: isSelected ? Colors.indigo[600] : Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    setState(() {
                                      _selectedChapter = chapter;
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
                ],
              ),
            ),
          ),

          // Materials List
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _fetchAllMaterials(),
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
                            setState(() {});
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

                final materials = snapshot.data ?? [];

                if (materials.isEmpty) {
                  return _buildEmptyState();
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    setState(() {});
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: materials.length,
                    itemBuilder: (context, index) {
                      final material = materials[index];
                      final files = material['files'] as List<dynamic>? ?? [];
                      final fileCount = files.length;
                      final educatorId = material['educatorId'] ?? '';
                      final educatorName = material['educatorName'] ?? 'Unknown Educator';

                      return Card(
                        color: Colors.white,
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => NoteDetailPage(
                                  materialData: material,
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Educator info
                                _buildEducatorInfo(educatorId, educatorName),
                                const SizedBox(height: 12),

                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  material['materialTitle'] ?? 'Untitled',
                                                  style: const TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 6,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: _subjectColors[material['materialSubject']],
                                                  borderRadius: BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  material['materialSubject'] ?? 'Unknown',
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
                                          Text(
                                            'Chapter : ${material['materialChapter'] ?? ''}',
                                            style: TextStyle(fontSize: 14, color: Colors.grey[700]),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          // Stats row

                                          SizedBox(height: 14),

                                          Row(
                                            children: [
                                              Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Created at: ${_formatDate(material['postedDate'].toDate())} — ${_formatTime(material['postedDate'].toDate())}',
                                                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),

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

                                          const SizedBox(height: 14),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.visibility,
                                                size: 16,
                                                color: Colors.grey[600],
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${material['totalViews'] ?? 0} views',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                              const SizedBox(width: 16),
                                              Icon(
                                                Icons.attach_file,
                                                size: 16,
                                                color: Colors.grey[600],
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '$fileCount file${fileCount != 1 ? 's' : ''}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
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
              color: Colors.blue,
              onPressed: () {
              },
              tooltip: context.localizations.materials,
            ),
            IconButton(
              icon: const Icon(Icons.quiz),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => QuizListPage()),
                );
              },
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
}