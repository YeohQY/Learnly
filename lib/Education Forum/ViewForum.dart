import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learnly/extensions/context_extension.dart';
import 'ForumDetail.dart';
import 'dart:convert';

class ViewForumPage extends StatefulWidget {
  const ViewForumPage({super.key});

  @override
  State<ViewForumPage> createState() => _ViewForumPageState();
}

class _ViewForumPageState extends State<ViewForumPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Map<String, dynamic>> _getUserData(String userID, String userRole) async {
    try {
      final collection = userRole == 'Educator' ? 'educators' : 'students';
      final userDoc = await _firestore
          .collection(collection)
          .where('uid', isEqualTo: userID)
          .limit(1)
          .get();
      return userDoc.docs.isNotEmpty ? userDoc.docs.first.data() : {};
    } catch (e) {
      print('Error fetching user data: $e');
      return {};
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          context.localizations.forum,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore.collection('ForumPosts').orderBy('forumPostedDate', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No forum posts available'));
          }

          final posts = snapshot.data!.docs;
          return ListView.builder(
            padding: const EdgeInsets.all(16.0),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index].data() as Map<String, dynamic>;
              final postId = posts[index].id;
              final userID = post['userID'] as String?;
              final userRole = post['userRole'] as String?;
              final postDate = (post['forumPostedDate'] as Timestamp?)?.toDate() ?? DateTime.now();
              final lastUpdateDate = (post['lastUpdateDate'] as Timestamp?)?.toDate();
              final images = List<String>.from(post['images'] ?? []);

              return FutureBuilder<Map<String, dynamic>>(
                future: _getUserData(userID ?? '', userRole ?? ''),
                builder: (context, userSnapshot) {
                  final userData = userSnapshot.data ?? {};
                  final userName = userData['userName'] ?? 'Unknown';
                  final userPicture = userData['userPicture'] as String?;

                  return Card(
                    color: Colors.white,
                    margin: const EdgeInsets.symmetric(vertical: 8.0),
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ForumPostDetailPage(postId: postId),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header with user info and time
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundImage: userPicture != null && userPicture.isNotEmpty
                                      ? MemoryImage(base64Decode(userPicture))
                                      : const AssetImage('assets/images/defaultUser.png') as ImageProvider,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        userName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (userRole != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: userRole == 'Educator' ? Colors.blue[100] : Colors.green[100],
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      userRole,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: userRole == 'Educator' ? Colors.blue[800] : Colors.green[800],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Post title
                            Text(
                              post['title'] ?? 'No Title',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Post content preview
                            Text(
                              post['content'] ?? 'No Content',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[700],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),

                            // Images preview
                            if (images.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Container(
                                height: 60,
                                child: ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: images.length > 3 ? 3 : images.length,
                                  itemBuilder: (context, imgIndex) {
                                    return Container(
                                      margin: const EdgeInsets.only(right: 8),
                                      child: Stack(
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.memory(
                                              base64Decode(images[imgIndex]),
                                              width: 60,
                                              height: 60,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          if (imgIndex == 2 && images.length > 3)
                                            Container(
                                              width: 60,
                                              height: 60,
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Center(
                                                child: Text(
                                                  '+${images.length - 3}',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],

                            const SizedBox(height: 12),

                            // Stats and dates
                            Row(
                              children: [
                                Icon(Icons.favorite, size: 16, color: Colors.red),
                                const SizedBox(width: 4),
                                Text('${post['likeCount'] ?? 0}'),
                                const SizedBox(width: 16),
                                Icon(Icons.remove_red_eye, size: 16, color: Colors.grey),
                                const SizedBox(width: 4),
                                Text('${post['viewCount'] ?? 0}'),
                                const SizedBox(width: 16),
                                Icon(Icons.comment, size: 16, color: Colors.blue),
                                const SizedBox(width: 4),
                                Text('${post['commentCount'] ?? 0}'),
                              ],
                            ),

                            const SizedBox(height: 8),

                            // Dates
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Posted at: ${_formatDate(postDate)} — ${_formatTime(postDate)}',
                                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                                if (lastUpdateDate != null) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.update, size: 14, color: Colors.grey[600]),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Latest Modified: ${_formatDate(lastUpdateDate)} — ${_formatTime(lastUpdateDate)}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ],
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
    );
  }
}