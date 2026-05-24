import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

class VideoTestPage extends StatefulWidget {
  const VideoTestPage({super.key});

  @override
  State<VideoTestPage> createState() => _VideoTestPageState();
}

class _VideoTestPageState extends State<VideoTestPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  List<Map<String, dynamic>> _videoMaterials = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadVideoMaterials();
  }

  Future<void> _loadVideoMaterials() async {
    setState(() => _isLoading = true);

    try {
      List<Map<String, dynamic>> allVideos = [];

      print('🔍 Starting to load video materials...');

      // FIXED: Iterate through each subject and their chapters to find videos
      for (String subject in ['Bahasa Melayu', 'English', 'Mathematics', 'History', 'Science']) {
        try {
          print('📚 Checking subject: $subject');

          // Get the subject document to find chapters
          final subjectRef = _firestore.collection('LearningMaterials').doc(subject);
          final subjectDoc = await subjectRef.get();

          if (subjectDoc.exists) {
            final data = subjectDoc.data();
            final chapters = data?['chapters'] as List<dynamic>? ?? [];

            print('   Found ${chapters.length} chapters: $chapters');

            // Load materials from each chapter
            for (String chapter in chapters) {
              try {
                print('   📖 Loading chapter: $chapter');

                final materialsSnapshot = await subjectRef
                    .collection(chapter)
                    .where('materialType', isEqualTo: 'Video') // Only get videos
                    .orderBy('postedDate', descending: true)
                    .get();

                print('      Found ${materialsSnapshot.docs.length} videos in $chapter');

                for (var doc in materialsSnapshot.docs) {
                  final materialData = doc.data();
                  materialData['documentId'] = doc.id;
                  materialData['chapterPath'] = chapter;

                  // Verify it has video files with URLs
                  final files = materialData['files'] as List<dynamic>? ?? [];
                  final hasValidVideo = files.any((file) =>
                  file['type'] == 'video' &&
                      file['url'] != null &&
                      file['url'].toString().isNotEmpty
                  );

                  if (hasValidVideo) {
                    allVideos.add(materialData);
                    print('      ✅ Added video: ${materialData['materialTitle']}');

                    // Log video URLs for debugging
                    for (var file in files) {
                      if (file['type'] == 'video') {
                        print('         📹 Video URL: ${file['url']}');
                      }
                    }
                  } else {
                    print('      ❌ Skipped material without valid video URL');
                  }
                }
              } catch (e) {
                print('   ❌ Error loading chapter $chapter: $e');
              }
            }
          } else {
            print('   ⚠️ Subject document does not exist: $subject');
          }
        } catch (e) {
          print('❌ Error loading subject $subject: $e');
        }
      }

      // Sort by date
      allVideos.sort((a, b) {
        final dateA = (a['postedDate'] as Timestamp?)?.toDate() ?? DateTime(2000);
        final dateB = (b['postedDate'] as Timestamp?)?.toDate() ?? DateTime(2000);
        return dateB.compareTo(dateA);
      });

      setState(() {
        _videoMaterials = allVideos;
        _isLoading = false;
      });

      print('🎯 TOTAL VIDEO MATERIALS LOADED: ${allVideos.length}');

    } catch (e) {
      print('❌ Error loading videos: $e');
      setState(() => _isLoading = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading videos: ${e.toString()}')),
        );
      }
    }
  }

  Widget _buildVideoThumbnail(String streamableUrl, String title) {
    final shortcode = Uri.parse(streamableUrl).pathSegments.last;
    final thumbnailUrl = 'https://cdn-cf-east.streamable.com/image/$shortcode.jpg';

    print('🖼️ Building thumbnail for: $thumbnailUrl');

    return GestureDetector(
      onTap: () => _playVideo(streamableUrl, title),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.network(
                thumbnailUrl,
                width: double.infinity,
                height: 200,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    width: double.infinity,
                    height: 200,
                    color: Colors.grey[300],
                    child: const Center(child: CircularProgressIndicator()),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  print('❌ Thumbnail error for $thumbnailUrl: $error');
                  return Container(
                    width: double.infinity,
                    height: 200,
                    color: Colors.grey[300],
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.video_library, size: 50),
                        SizedBox(height: 8),
                        Text('Video Thumbnail', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                  );
                },
              ),
              Container(
                width: double.infinity,
                height: 200,
                color: Colors.black.withOpacity(0.3),
              ),
              const CircleAvatar(
                radius: 30,
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.play_arrow,
                  size: 40,
                  color: Colors.black,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _playVideo(String streamableUrl, String title) {
    print('🎬 Playing video: $streamableUrl');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.9,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[400],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Title
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            // Show Streamable URL for debugging
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'URL: $streamableUrl',
                  style: const TextStyle(fontSize: 10, color: Colors.blue),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Video options
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Inline player option
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => StreamableVideoPlayer(
                            videoUrl: streamableUrl,
                            title: title,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.play_circle_filled),
                    label: const Text('Play in App'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 16,
                      ),
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // External browser option
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      final shortcode = Uri.parse(streamableUrl).pathSegments.last;
                      final uri = Uri.parse('https://streamable.com/$shortcode');

                      print('🌐 Opening in browser: $uri');

                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      } else {
                        print('❌ Cannot launch URL: $uri');
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Cannot open video in browser')),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open in Browser'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Test direct Streamable URL
                  TextButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      final uri = Uri.parse(streamableUrl);

                      print('🔗 Testing direct URL: $uri');

                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      } else {
                        print('❌ Cannot launch direct URL: $uri');
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Cannot open direct URL')),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.link),
                    label: const Text('Test Direct URL'),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Video Materials Test'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadVideoMaterials,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _videoMaterials.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.video_library, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'No video materials found',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                // Debug: Test with manual data
                setState(() {
                  _videoMaterials = [
                    {
                      'materialTitle': 'Test Video',
                      'materialDescription': 'This is a test video',
                      'educatorName': 'Test Educator',
                      'totalViews': 0,
                      'files': [
                        {
                          'type': 'video',
                          'name': 'test.mp4',
                          'url': 'https://streamable.com/test123', // Replace with actual URL
                        }
                      ]
                    }
                  ];
                });
              },
              child: const Text('Add Test Video'),
            ),
          ],
        ),
      )
          : Column(
        children: [
          // Debug info
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: Colors.blue.withOpacity(0.1),
            child: Text(
              'Found ${_videoMaterials.length} video materials',
              style: const TextStyle(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
          // Video list
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _videoMaterials.length,
              itemBuilder: (context, index) {
                final material = _videoMaterials[index];
                final files = material['files'] as List<dynamic>? ?? [];
                final videoFile = files.firstWhere(
                      (file) => file['type'] == 'video',
                  orElse: () => null,
                );

                if (videoFile == null || videoFile['url'] == null) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    child: ListTile(
                      leading: const Icon(Icons.error, color: Colors.red),
                      title: Text(material['materialTitle'] ?? 'Untitled'),
                      subtitle: const Text('No valid video URL found'),
                    ),
                  );
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildVideoThumbnail(
                        videoFile['url'],
                        material['materialTitle'] ?? 'Untitled',
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              material['materialTitle'] ?? 'Untitled',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              material['materialDescription'] ?? '',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            // Debug: Show video URL
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Video URL: ${videoFile['url']}',
                                style: const TextStyle(fontSize: 10, color: Colors.green),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.person, size: 16, color: Colors.grey[600]),
                                const SizedBox(width: 4),
                                Text(
                                  material['educatorName'] ?? 'Unknown',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const Spacer(),
                                Icon(Icons.remove_red_eye, size: 16, color: Colors.grey[600]),
                                const SizedBox(width: 4),
                                Text(
                                  '${material['totalViews'] ?? 0} views',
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Streamable Video Player Widget (Enhanced with better error handling)
class StreamableVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final String title;

  const StreamableVideoPlayer({
    Key? key,
    required this.videoUrl,
    required this.title,
  }) : super(key: key);

  @override
  State<StreamableVideoPlayer> createState() => _StreamableVideoPlayerState();
}

class _StreamableVideoPlayerState extends State<StreamableVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      print('🎬 Initializing video player for: ${widget.videoUrl}');

      // Get the direct video URL from Streamable
      final shortcode = Uri.parse(widget.videoUrl).pathSegments.last;
      final videoUrl = 'https://cdn-cf-east.streamable.com/video/mp4/$shortcode.mp4';

      print('📹 Direct video URL: $videoUrl');

      _controller = VideoPlayerController.network(videoUrl)
        ..initialize().then((_) {
          print('✅ Video player initialized successfully');
          setState(() {
            _isInitialized = true;
            _isLoading = false;
          });
          _controller!.play();
        }).catchError((error) {
          print('❌ Video player initialization failed: $error');
          setState(() {
            _errorMessage = 'Failed to load video: $error';
            _isLoading = false;
          });
        });
    } catch (e) {
      print('❌ Error in _initializeVideo: $e');
      setState(() {
        _errorMessage = 'Error initializing video: $e';
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: _isLoading
            ? const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Colors.white),
            SizedBox(height: 16),
            Text(
              'Loading video...',
              style: TextStyle(color: Colors.white),
            ),
          ],
        )
            : _errorMessage != null
            ? Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error, color: Colors.red, size: 64),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                // Try opening in browser as fallback
                final shortcode = Uri.parse(widget.videoUrl).pathSegments.last;
                final uri = Uri.parse('https://streamable.com/$shortcode');

                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                  Navigator.pop(context);
                }
              },
              child: const Text('Open in Browser'),
            ),
          ],
        )
            : _isInitialized && _controller != null
            ? AspectRatio(
          aspectRatio: _controller!.value.aspectRatio,
          child: VideoPlayer(_controller!),
        )
            : const Text(
          'Video not available',
          style: TextStyle(color: Colors.white),
        ),
      ),
      floatingActionButton: _isInitialized && _controller != null
          ? FloatingActionButton(
        onPressed: () {
          setState(() {
            _controller!.value.isPlaying
                ? _controller!.pause()
                : _controller!.play();
          });
        },
        child: Icon(
          _controller!.value.isPlaying ? Icons.pause : Icons.play_arrow,
        ),
      )
          : null,
    );
  }
}