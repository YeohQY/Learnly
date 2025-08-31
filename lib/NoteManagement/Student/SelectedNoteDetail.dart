import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:video_player/video_player.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;

class SelectedNoteDetailPage extends StatefulWidget {
  final Map<String, dynamic> materialData;
  final bool openForDownload;

  const SelectedNoteDetailPage({
    super.key,
    required this.materialData,
    this.openForDownload = false,
  });

  @override
  State<SelectedNoteDetailPage> createState() => _SelectedNoteDetailPageState();
}

class _SelectedNoteDetailPageState extends State<SelectedNoteDetailPage> {
  int _currentFileIndex = 0;
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  bool _isFetchingStreamableUrl = false;
  String? _streamableDirectUrl;
  String? _streamableError;

  final Map<String, Color> _subjectColors = {
    'Bahasa Melayu': Colors.purple,
    'English': Colors.blue,
    'Mathematics': Colors.orange,
    'History': Colors.green,
    'Science': Colors.red,
  };

  // Streamable credentials
  static const String _streamableUsername = 'yeohqiyaoahyao@gmail.com';
  static const String _streamablePassword = 'Yeohqiyaoahyao@5546';

  @override
  void initState() {
    super.initState();
    _initializeContent();
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  void _initializeContent() {
    final files = widget.materialData['files'] as List<dynamic>? ?? [];
    if (files.isNotEmpty && files[0]['type'] == 'video') {
      _initializeVideo(files[0]);
    }
  }

  // Helper method to create Streamable auth header
  String _getStreamableAuthHeader(String username, String password) {
    final credentials = base64Encode(utf8.encode('$username:$password'));
    return 'Basic $credentials';
  }

  Future<void> _initializeVideo(Map<String, dynamic> videoFile) async {
    try {
      if (videoFile['url'] != null) {
        // This is a Streamable video
        final videoUrl = videoFile['url'];
        print('Streamable video detected: $videoUrl');

        setState(() {
          _isFetchingStreamableUrl = true;
          _streamableError = null;
        });

        // Extract shortcode from URL
        final uri = Uri.parse(videoUrl);
        final shortcode = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : null;

        if (shortcode == null) {
          throw Exception('Invalid Streamable URL - no shortcode found');
        }

        final response = await http.get(
          Uri.parse('https://api.streamable.com/videos/$shortcode'),
          headers: {
            'Authorization': _getStreamableAuthHeader(
                _streamableUsername,
                _streamablePassword
            ),
          },
        );

        if (response.statusCode == 200) {
          final jsonResponse = json.decode(response.body);
          final files = jsonResponse['files'] as Map<String, dynamic>?;

          // Try to get the best quality video available
          String? videoUrl;
          if (files?['mp4'] != null) {
            videoUrl = files!['mp4']['url'];
          } else if (files?['mp4-mobile'] != null) {
            videoUrl = files!['mp4-mobile']['url'];
          }

          if (videoUrl != null) {
            // Prepend https: if URL starts with //
            if (videoUrl.startsWith('//')) {
              videoUrl = 'https:$videoUrl';
            }

            setState(() {
              _streamableDirectUrl = videoUrl;
            });

            _videoController = VideoPlayerController.networkUrl(
              Uri.parse(videoUrl),
            )..initialize().then((_) {
              setState(() {
                _isVideoInitialized = true;
                _isFetchingStreamableUrl = false;
              });
            }).catchError((e) {
              setState(() {
                _isFetchingStreamableUrl = false;
                _streamableError = 'Failed to initialize video player';
              });
              print('Video player initialization error: $e');
            });
          } else {
            throw Exception('No playable video URL found in Streamable response');
          }
        } else {
          throw Exception('Streamable API returned status ${response.statusCode}');
        }
      } else if (videoFile['base64'] != null) {
        // Local video file
        final base64String = videoFile['base64'];
        final bytes = base64Decode(base64String);

        final tempDir = await getTemporaryDirectory();
        final tempFile = File('${tempDir.path}/${videoFile['name']}');
        await tempFile.writeAsBytes(bytes);

        _videoController = VideoPlayerController.file(tempFile)
          ..initialize().then((_) {
            setState(() {
              _isVideoInitialized = true;
            });
          });
      }
    } catch (e) {
      print('Error initializing video: $e');
      setState(() {
        _isFetchingStreamableUrl = false;
        _streamableError = 'Failed to load video. Tap to try in browser.';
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

  Future<void> _downloadFile() async {
    final files = widget.materialData['files'] as List<dynamic>? ?? [];
    if (files.isEmpty) return;

    final currentFile = files[_currentFileIndex];

    // Request storage permission
    final status = await Permission.storage.request();
    if (!status.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Storage permission denied')),
        );
      }
      return;
    }

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
    });

    try {
      String fileName = currentFile['name'] ?? 'download';

      // Handle different file types
      if (currentFile['type'] == 'video' && currentFile['url'] != null) {
        // For Streamable videos, check if we have direct URL
        if (_streamableDirectUrl != null) {
          // Download the video file from Streamable
          final response = await http.get(Uri.parse(_streamableDirectUrl!));
          if (response.statusCode == 200) {
            // Get downloads directory
            Directory? downloadsDir;
            if (Platform.isAndroid) {
              downloadsDir = Directory('/storage/emulated/0/Download');
            } else {
              downloadsDir = await getApplicationDocumentsDirectory();
            }

            // Create file path with .mp4 extension if not present
            if (!fileName.endsWith('.mp4')) {
              fileName = '${fileName}.mp4';
            }
            final filePath = '${downloadsDir.path}/$fileName';
            final file = File(filePath);

            // Write file
            await file.writeAsBytes(response.bodyBytes);

            setState(() {
              _downloadProgress = 1.0;
            });

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Video download successful'),
                  duration: const Duration(seconds: 5),
                ),
              );
            }
          } else {
            throw Exception('Failed to download video');
          }
        } else {
          // If no direct URL, open in browser
          final url = Uri.parse(currentFile['url']);
          if (await canLaunchUrl(url)) {
            await launchUrl(url, mode: LaunchMode.externalApplication);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Opening video in browser...')),
              );
            }
          }
        }
      } else if (currentFile['base64'] != null) {
        // For base64 encoded files (images, PDFs, local videos)
        final base64String = currentFile['base64'];
        final bytes = base64Decode(base64String);

        // Get downloads directory - Use the original path structure for PDFs
        Directory? downloadsDir;
        if (Platform.isAndroid) {
          downloadsDir = Directory('/storage/emulated/0/Download');
        } else {
          downloadsDir = await getApplicationDocumentsDirectory();
        }

        // Create file path
        final filePath = '${downloadsDir.path}/$fileName';
        final file = File(filePath);

        // Write file
        await file.writeAsBytes(bytes);

        setState(() {
          _downloadProgress = 1.0;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Material download successful'),
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    } catch (e) {
      print('Error downloading file: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Download failed — this file has already been downloaded to your device')),
        );
      }
    } finally {
      setState(() {
        _isDownloading = false;
      });
    }
  }

  Widget _buildFileViewer() {
    final files = widget.materialData['files'] as List<dynamic>? ?? [];
    if (files.isEmpty) {
      return const Center(
        child: Text('No files available'),
      );
    }

    final currentFile = files[_currentFileIndex];
    final fileType = currentFile['type'];

    switch (fileType) {
      case 'image':
        return _buildImageViewer(currentFile);
      case 'pdf':
        return _buildPdfViewer(currentFile);
      case 'video':
        return _buildVideoPlayer(currentFile);
      default:
        return const Center(
          child: Text('Unsupported file type'),
        );
    }
  }

  Widget _buildImageViewer(Map<String, dynamic> imageFile) {
    final base64String = imageFile['base64'];
    if (base64String == null) {
      return const Center(
        child: Text('No image data available'),
      );
    }

    final bytes = base64Decode(base64String);

    return InteractiveViewer(
      minScale: 0.5,
      maxScale: 4.0,
      child: Center(
        child: Image.memory(
          bytes,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  Widget _buildPdfViewer(Map<String, dynamic> pdfFile) {
    final base64String = pdfFile['base64'];
    final bytes = base64Decode(base64String);

    return FutureBuilder<String>(
      future: _savePdfToTemp(bytes, pdfFile['name']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text('Error loading PDF: ${snapshot.error}'),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    setState(() {});
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        return PDFView(
          filePath: snapshot.data!,
          enableSwipe: true,
          swipeHorizontal: false,
          autoSpacing: true,
          pageFling: true,
          onError: (error) {
            print('PDF Error: $error');
          },
          onPageError: (page, error) {
            print('PDF Page Error: $page: $error');
          },
        );
      },
    );
  }

  Future<String> _savePdfToTemp(Uint8List bytes, String fileName) async {
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsBytes(bytes);
    return tempFile.path;
  }

  Widget _buildVideoPlayer(Map<String, dynamic> videoFile) {
    // Loading state
    if (_isFetchingStreamableUrl) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 16),
              Text(
                'Loading video...',
                style: TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
      );
    }

    // Error state with fallback to browser
    if (_streamableError != null && videoFile['url'] != null) {
      return GestureDetector(
        onTap: () async {
          final url = Uri.parse(videoFile['url']);
          try {
            bool launched = false;

            // Try different launch modes
            try {
              launched = await launchUrl(
                url,
                mode: LaunchMode.externalApplication,
              );
            } catch (e) {
              print('External launch failed: $e');
            }

            if (!launched) {
              try {
                launched = await launchUrl(
                  url,
                  mode: LaunchMode.platformDefault,
                );
              } catch (e) {
                print('Platform default launch failed: $e');
              }
            }

            if (!launched && mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Could not open video. Please check your browser settings.'),
                ),
              );
            }
          } catch (e) {
            print('Error launching URL: $e');
          }
        },
        child: Container(
          color: Colors.black,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  _streamableError!,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Open in Browser',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Streamable video player
    if (_streamableDirectUrl != null && _isVideoInitialized) {
      return Container(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: _videoController!.value.aspectRatio,
              child: VideoPlayer(_videoController!),
            ),
            // Video controls overlay
            _VideoControlsOverlay(
              controller: _videoController!,
            ),
          ],
        ),
      );
    }

    // Local video player (base64)
    if (videoFile['base64'] != null) {
      if (_videoController == null || !_isVideoInitialized) {
        return const Center(child: CircularProgressIndicator());
      }

      return Container(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AspectRatio(
              aspectRatio: _videoController!.value.aspectRatio,
              child: VideoPlayer(_videoController!),
            ),
            // Video controls overlay
            _VideoControlsOverlay(
              controller: _videoController!,
            ),
          ],
        ),
      );
    }

    // No video data available
    return Container(
      color: Colors.black,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red),
            SizedBox(height: 16),
            Text(
              'No video data available',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMaterialInfo() {
    final material = widget.materialData;
    final files = material['files'] as List<dynamic>? ?? [];
    final currentFile = files.isNotEmpty ? files[_currentFileIndex] : null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  material['materialTitle'] ?? 'Untitled',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: _subjectColors[material['materialSubject']],
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  material['materialSubject'] ?? 'Unknown Chapter',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),

          Text(
            'Chapter: ${material['materialChapter'] ?? 'Unknown Chapter'}',
            style: const TextStyle(fontSize: 15),
          ),

          const SizedBox(height: 4),

          Text(
            'Created at: ${_formatDate(material['postedDate'].toDate())} — ${_formatTime(material['postedDate'].toDate())}',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
            ),
          ),

          if (material['lastUpdateDate'] != null) ...[
            const SizedBox(height: 4),
            Text(
              'Latest Updated: ${_formatDate(material['lastUpdateDate'].toDate())} — ${_formatTime(material['lastUpdateDate'].toDate())}',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
              ),
            ),
          ],

          if (files.length > 0) ...[
            const Divider(),
            const SizedBox(height: 8),
            SizedBox(
              height: 60,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: files.length,
                itemBuilder: (context, index) {
                  final file = files[index];
                  final isSelected = index == _currentFileIndex;

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _currentFileIndex = index;
                        if (file['type'] == 'video') {
                          _videoController?.dispose();
                          _videoController = null;
                          _isVideoInitialized = false;
                          _streamableDirectUrl = null;
                          _streamableError = null;
                          _initializeVideo(file);
                        }
                        // No special handling needed for images anymore - they display directly
                      });
                    },
                    child: Container(
                      width: 60,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.blue[100] : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? Colors.blue : Colors.grey[300]!,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            file['type'] == 'image' ? Icons.image :
                            file['type'] == 'pdf' ? Icons.picture_as_pdf :
                            Icons.video_file,
                            color: file['type'] == 'image' ? Colors.green :
                            file['type'] == 'pdf' ? Colors.red :
                            Colors.blue,
                            size: 24,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Material Detail',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
        ),
        actions: [
          if (_isDownloading)
            SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                value: _downloadProgress > 0 ? _downloadProgress : null,
                strokeWidth: 3,
                color: Colors.white,
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.download, size: 32),
              onPressed: _downloadFile,
              style: IconButton.styleFrom(
                foregroundColor: Colors.white,
              ),
            ),
        ],
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: _buildFileViewer(),
          ),
          _buildMaterialInfo(),
        ],
      ),
    );
  }
}

// Custom video controls overlay widget
class _VideoControlsOverlay extends StatefulWidget {
  final VideoPlayerController controller;

  const _VideoControlsOverlay({
    required this.controller,
  });

  @override
  State<_VideoControlsOverlay> createState() => _VideoControlsOverlayState();
}

class _VideoControlsOverlayState extends State<_VideoControlsOverlay> {
  bool _showControls = true;
  late VoidCallback _listener;

  @override
  void initState() {
    super.initState();
    _listener = () {
      if (mounted) setState(() {});
    };
    widget.controller.addListener(_listener);

    // Hide controls after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && widget.controller.value.isPlaying) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_listener);
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(duration.inHours);
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return duration.inHours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _showControls = !_showControls;
        });
        if (_showControls && widget.controller.value.isPlaying) {
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted && widget.controller.value.isPlaying) {
              setState(() {
                _showControls = false;
              });
            }
          });
        }
      },
      child: AnimatedOpacity(
        opacity: _showControls ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        child: Container(
          color: Colors.black45,
          child: Stack(
            children: [
              // Play/Pause button
              Center(
                child: IconButton(
                  iconSize: 64,
                  icon: Icon(
                    widget.controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    setState(() {
                      if (widget.controller.value.isPlaying) {
                        widget.controller.pause();
                        _showControls = true;
                      } else {
                        widget.controller.play();
                        // Hide controls after play
                        Future.delayed(const Duration(seconds: 3), () {
                          if (mounted) {
                            setState(() {
                              _showControls = false;
                            });
                          }
                        });
                      }
                    });
                  },
                ),
              ),
              // Progress bar and time
              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: Column(
                  children: [
                    VideoProgressIndicator(
                      widget.controller,
                      allowScrubbing: true,
                      colors: const VideoProgressColors(
                        playedColor: Colors.teal,
                        bufferedColor: Colors.white30,
                        backgroundColor: Colors.white24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatDuration(widget.controller.value.position),
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                        Text(
                          _formatDuration(widget.controller.value.duration),
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}