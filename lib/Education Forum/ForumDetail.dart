import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:learnly/extensions/context_extension.dart';
import 'dart:convert';

class ForumPostDetailPage extends StatefulWidget {
  final String postId;

  const ForumPostDetailPage({super.key, required this.postId});

  @override
  State<ForumPostDetailPage> createState() => _ForumPostDetailPageState();
}

class _ForumPostDetailPageState extends State<ForumPostDetailPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TextEditingController _commentController = TextEditingController();
  bool _isLoading = false;
  List<String> _viewedBy = [];
  List<String> _likedBy = [];

  final Map<String, Map<String, dynamic>> _userCache = {};
  final Map<String, StreamController<Map<String, dynamic>>> _userStreamControllers = {};

  String _formatTimeDifference(DateTime postDate) {
    final now = DateTime.now();
    final difference = now.difference(postDate);
    if (difference.inMinutes < 1) return 'just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes} minutes ago';
    if (difference.inHours < 24) return '${difference.inHours} hours ago';
    return '${difference.inDays} days ago';
  }

  @override
  void initState() {
    super.initState();
    _loadPostData();
  }

  @override
  void dispose() {
    _commentController.dispose();
    // Clean up stream controllers
    for (var controller in _userStreamControllers.values) {
      controller.close();
    }
    super.dispose();
  }

  Future<void> _loadPostData() async {
    try {
      final postDoc = await _firestore.collection('ForumPosts').doc(widget.postId).get();
      if (postDoc.exists && mounted) {
        setState(() {
          _viewedBy = List<String>.from(postDoc.data()?['viewedBy'] ?? []);
          _likedBy = List<String>.from(postDoc.data()?['likedBy'] ?? []);
        });
        _trackView();
      }
    } catch (e) {
      print('Error loading post data: $e');
    }
  }

  Future<void> _trackView() async {
    final user = _auth.currentUser;
    if (user == null || _viewedBy.contains(user.uid)) return;

    try {
      await _firestore.collection('ForumPosts').doc(widget.postId).update({
        'viewCount': FieldValue.increment(1),
        'viewedBy': FieldValue.arrayUnion([user.uid]),
      });
      if (mounted) {
        setState(() => _viewedBy.add(user.uid));
      }
    } catch (e) {
      print('Error tracking view: $e');
    }
  }

  Future<void> _toggleLike() async {
    final user = _auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login to like posts')),
      );
      return;
    }

    // Optimistic update
    final wasLiked = _likedBy.contains(user.uid);
    setState(() {
      if (wasLiked) {
        _likedBy.remove(user.uid);
      } else {
        _likedBy.add(user.uid);
      }
    });

    try {
      if (wasLiked) {
        await _firestore.collection('ForumPosts').doc(widget.postId).update({
          'likeCount': FieldValue.increment(-1),
          'likedBy': FieldValue.arrayRemove([user.uid]),
        });
      } else {
        await _firestore.collection('ForumPosts').doc(widget.postId).update({
          'likeCount': FieldValue.increment(1),
          'likedBy': FieldValue.arrayUnion([user.uid]),
        });
      }
    } catch (e) {
      // Revert optimistic update on error
      if (mounted) {
        setState(() {
          if (wasLiked) {
            _likedBy.add(user.uid);
          } else {
            _likedBy.remove(user.uid);
          }
        });
      }
      print('Error toggling like: $e');
    }
  }

  // Optimized user data fetching with caching
  Future<Map<String, dynamic>> _getUserData(String userID) async {
    if (_userCache.containsKey(userID)) {
      return _userCache[userID]!;
    }

    try {
      final educatorDoc = await _firestore
          .collection('educators')
          .where('uid', isEqualTo: userID)
          .limit(1)
          .get();

      if (educatorDoc.docs.isNotEmpty) {
        final data = educatorDoc.docs.first.data();
        _userCache[userID] = data;
        return data;
      }

      final studentDoc = await _firestore
          .collection('students')
          .where('uid', isEqualTo: userID)
          .limit(1)
          .get();

      if (studentDoc.docs.isNotEmpty) {
        final data = studentDoc.docs.first.data();
        _userCache[userID] = data;
        return data;
      }

      return {};
    } catch (e) {
      print('Error fetching user data: $e');
      return {};
    }
  }

  Future<void> _toggleCommentLike(String commentId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final commentRef = _firestore
          .collection('ForumPosts')
          .doc(widget.postId)
          .collection('comments')
          .doc(commentId);

      final commentDoc = await commentRef.get();
      final likedBy = List<String>.from(commentDoc.data()?['likedBy'] ?? []);

      if (likedBy.contains(user.uid)) {
        await commentRef.update({
          'likeCount': FieldValue.increment(-1),
          'likedBy': FieldValue.arrayRemove([user.uid]),
        });
      } else {
        await commentRef.update({
          'likeCount': FieldValue.increment(1),
          'likedBy': FieldValue.arrayUnion([user.uid]),
        });
      }
    } catch (e) {
      print('Error toggling comment like: $e');
    }
  }

  Future<void> _toggleReplyLike(String commentId, String replyId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final replyRef = _firestore
          .collection('ForumPosts')
          .doc(widget.postId)
          .collection('comments')
          .doc(commentId)
          .collection('replies')
          .doc(replyId);

      final replyDoc = await replyRef.get();
      final likedBy = List<String>.from(replyDoc.data()?['likedBy'] ?? []);

      if (likedBy.contains(user.uid)) {
        await replyRef.update({
          'likeCount': FieldValue.increment(-1),
          'likedBy': FieldValue.arrayRemove([user.uid]),
        });
      } else {
        await replyRef.update({
          'likeCount': FieldValue.increment(1),
          'likedBy': FieldValue.arrayUnion([user.uid]),
        });
      }
    } catch (e) {
      print('Error toggling reply like: $e');
    }
  }

  Future<void> _addComment() async {
    if (_commentController.text.trim().isEmpty) return;

    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final userData = await _getUserData(user.uid);
      final userName = userData['userName'] ?? 'Unknown';
      final userPicture = userData['userPicture'] ?? '';

      await _firestore.collection('ForumPosts').doc(widget.postId).collection('comments').add({
        'userID': user.uid,
        'userName': userName,
        'userPicture': userPicture,
        'comment': _commentController.text.trim(),
        'timestamp': FieldValue.serverTimestamp(),
        'likeCount': 0,
        'likedBy': [],
        'replyCount': 0,
      });

      await _firestore.collection('ForumPosts').doc(widget.postId).update({
        'commentCount': FieldValue.increment(1),
      });

      _commentController.clear();
      Navigator.pop(context);
    } catch (e) {
      print('Error adding comment: $e');
    }
  }

  Future<void> _addReply(String commentId, String replyText) async {
    if (replyText.trim().isEmpty) return;

    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final userData = await _getUserData(user.uid);
      final userName = userData['userName'] ?? 'Unknown';
      final userPicture = userData['userPicture'] ?? '';

      await _firestore
          .collection('ForumPosts')
          .doc(widget.postId)
          .collection('comments')
          .doc(commentId)
          .collection('replies')
          .add({
        'userID': user.uid,
        'userName': userName,
        'userPicture': userPicture,
        'reply': replyText.trim(),
        'timestamp': FieldValue.serverTimestamp(),
        'likeCount': 0,
        'likedBy': [],
      });

      await _firestore
          .collection('ForumPosts')
          .doc(widget.postId)
          .collection('comments')
          .doc(commentId)
          .update({
        'replyCount': FieldValue.increment(1),
      });
    } catch (e) {
      print('Error adding reply: $e');
    }
  }

  void _showReplyDialog(String commentId) {
    final replyController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Add Reply'),
        content: TextField(
          controller: replyController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Enter your reply',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _addReply(commentId, replyController.text);
            },
            child: const Text('Reply'),
          ),
        ],
      ),
    );
  }

  Widget _buildImageGallery(List<String> images) {
    if (images.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 200,
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: PageView.builder(
        itemCount: images.length,
        itemBuilder: (context, index) {
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                base64Decode(images[index]),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: Colors.grey[300],
                    child: const Center(
                      child: Icon(Icons.broken_image, size: 50),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(

        title: Text(
          context.localizations.forumDetail,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.indigo[600],
        elevation: 0,
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _firestore.collection('ForumPosts').doc(widget.postId).snapshots(),
        builder: (context, postSnapshot) {
          if (postSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (postSnapshot.hasError) {
            return Center(child: Text('Error: ${postSnapshot.error}'));
          }
          if (!postSnapshot.hasData || !postSnapshot.data!.exists) {
            return const Center(child: Text('Post not found'));
          }

          final post = postSnapshot.data!.data() as Map<String, dynamic>;
          final userID = post['userID'] as String?;
          final images = List<String>.from(post['images'] ?? []);

          return FutureBuilder<Map<String, dynamic>>(
            future: _getUserData(userID ?? ''),
            builder: (context, authorSnapshot) {
              final authorData = authorSnapshot.data ?? {};
              final authorName = authorData['userName'] ?? 'Unknown';
              final authorPicture = authorData['userPicture'] ?? '';

              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Author info
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundImage: authorPicture.isNotEmpty
                                    ? MemoryImage(base64Decode(authorPicture))
                                    : const AssetImage('assets/images/defaultUser.png') as ImageProvider,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                authorName,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Post title
                          Text(
                            post['title'] ?? 'No Title',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Post content
                          Text(
                            post['content'] ?? 'No Content',
                            style: const TextStyle(fontSize: 16),
                          ),

                          // Images
                          _buildImageGallery(images),

                          const SizedBox(height: 16),

                          // Stats and actions
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      _likedBy.contains(_auth.currentUser?.uid)
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color: Colors.red,
                                    ),
                                    onPressed: _toggleLike,
                                  ),
                                  Text('${post['likeCount'] ?? 0}'),
                                  const SizedBox(width: 16),
                                  const Icon(Icons.remove_red_eye, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Text('${post['viewCount'] ?? 0}'),
                                  const SizedBox(width: 16),
                                  const Icon(Icons.comment, color: Colors.blue),
                                  const SizedBox(width: 4),
                                  Text('${post['commentCount'] ?? 0}'),
                                ],
                              ),
                              Text(
                                _formatTimeDifference(post['forumPostedDate']?.toDate() ?? DateTime.now()),
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ],
                          ),

                          const Divider(thickness: 1),

                          // Comments section header
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
                              children: [
                                const Text(
                                  'Comments',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: () {
                                    showDialog(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        backgroundColor: Colors.white,
                                        title: const Text('Add Comment'),
                                        content: TextField(
                                          controller: _commentController,
                                          maxLines: 3,
                                          decoration: const InputDecoration(
                                            hintText: 'Enter your comment',
                                            border: OutlineInputBorder(),
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(context),
                                            child: const Text('Cancel'),
                                          ),
                                          TextButton(
                                            onPressed: _addComment,
                                            child: const Text('Submit'),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                  child: const Text('Add Comment'),
                                ),
                              ],
                            ),
                          ),

                          // Comments list with optimized rebuilding
                          StreamBuilder<QuerySnapshot>(
                            stream: _firestore
                                .collection('ForumPosts')
                                .doc(widget.postId)
                                .collection('comments')
                                .orderBy('timestamp', descending: false)
                                .snapshots(),
                            builder: (context, commentSnapshot) {
                              if (commentSnapshot.connectionState == ConnectionState.waiting) {
                                return const Center(child: CircularProgressIndicator());
                              }
                              if (!commentSnapshot.hasData || commentSnapshot.data!.docs.isEmpty) {
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Text('No comments yet'),
                                  ),
                                );
                              }

                              final comments = commentSnapshot.data!.docs;
                              return ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: comments.length,
                                itemBuilder: (context, index) {
                                  final commentDoc = comments[index];
                                  final comment = commentDoc.data() as Map<String, dynamic>;
                                  final commentId = commentDoc.id;

                                  return _CommentWidget(
                                    key: ValueKey(commentId),
                                    comment: comment,
                                    commentId: commentId,
                                    postId: widget.postId,
                                    getUserData: _getUserData,
                                    onToggleLike: () => _toggleCommentLike(commentId),
                                    onReply: () => _showReplyDialog(commentId),
                                    onToggleReplyLike: _toggleReplyLike,
                                    formatTimeDifference: _formatTimeDifference,
                                  );
                                },
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _CommentWidget extends StatelessWidget {
  final Map<String, dynamic> comment;
  final String commentId;
  final String postId;
  final Future<Map<String, dynamic>> Function(String) getUserData;
  final VoidCallback onToggleLike;
  final VoidCallback onReply;
  final Function(String, String) onToggleReplyLike;
  final String Function(DateTime) formatTimeDifference;

  const _CommentWidget({
    Key? key,
    required this.comment,
    required this.commentId,
    required this.postId,
    required this.getUserData,
    required this.onToggleLike,
    required this.onReply,
    required this.onToggleReplyLike,
    required this.formatTimeDifference,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final likedBy = List<String>.from(comment['likedBy'] ?? []);
    final isLiked = likedBy.contains(FirebaseAuth.instance.currentUser?.uid);
    final likeCount = comment['likeCount'] ?? 0;
    final replyCount = comment['replyCount'] ?? 0;

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Comment header
            FutureBuilder<Map<String, dynamic>>(
              future: getUserData(comment['userID'] ?? ''),
              builder: (context, userSnapshot) {
                final userData = userSnapshot.data ?? {};
                final userName = userData['userName'] ?? comment['userName'] ?? 'Unknown';
                final userPicture = userData['userPicture'] ?? comment['userPicture'] ?? '';

                return Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundImage: userPicture.isNotEmpty
                          ? MemoryImage(base64Decode(userPicture))
                          : const AssetImage('assets/images/defaultUser.png') as ImageProvider,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        userName,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      formatTimeDifference(comment['timestamp']?.toDate() ?? DateTime.now()),
                      style: TextStyle(color: Colors.grey[600], fontSize: 12),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),

            // Comment text
            Text(
              comment['comment'] ?? 'No comment',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 8),

            // Comment actions
            Row(
              children: [
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    isLiked ? Icons.favorite : Icons.favorite_border,
                    color: Colors.red,
                    size: 16,
                  ),
                  onPressed: onToggleLike,
                ),
                Text('$likeCount', style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 16),
                TextButton(
                  onPressed: onReply,
                  child: const Text('Reply', style: TextStyle(fontSize: 12)),
                ),
                if (replyCount > 0) ...[
                  const SizedBox(width: 8),
                  Text('$replyCount replies', style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
              ],
            ),

            // Replies
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('ForumPosts')
                  .doc(postId)
                  .collection('comments')
                  .doc(commentId)
                  .collection('replies')
                  .orderBy('timestamp', descending: false)
                  .snapshots(),
              builder: (context, replySnapshot) {
                if (!replySnapshot.hasData || replySnapshot.data!.docs.isEmpty) {
                  return const SizedBox.shrink();
                }

                final replies = replySnapshot.data!.docs;
                return Padding(
                  padding: const EdgeInsets.only(left: 24, top: 8),
                  child: Column(
                    children: replies.map((replyDoc) {
                      final reply = replyDoc.data() as Map<String, dynamic>;
                      final replyId = replyDoc.id;

                      return _ReplyWidget(
                        key: ValueKey(replyId),
                        reply: reply,
                        replyId: replyId,
                        commentId: commentId,
                        getUserData: getUserData,
                        onToggleLike: () => onToggleReplyLike(commentId, replyId),
                        formatTimeDifference: formatTimeDifference,
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Separate widget for replies to reduce rebuilds
class _ReplyWidget extends StatelessWidget {
  final Map<String, dynamic> reply;
  final String replyId;
  final String commentId;
  final Future<Map<String, dynamic>> Function(String) getUserData;
  final VoidCallback onToggleLike;
  final String Function(DateTime) formatTimeDifference;

  const _ReplyWidget({
    Key? key,
    required this.reply,
    required this.replyId,
    required this.commentId,
    required this.getUserData,
    required this.onToggleLike,
    required this.formatTimeDifference,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final replyLikedBy = List<String>.from(reply['likedBy'] ?? []);
    final isReplyLiked = replyLikedBy.contains(FirebaseAuth.instance.currentUser?.uid);
    final replyLikeCount = reply['likeCount'] ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: getUserData(reply['userID'] ?? ''),
            builder: (context, replyUserSnapshot) {
              final replyUserData = replyUserSnapshot.data ?? {};
              final replyUserName = replyUserData['userName'] ?? reply['userName'] ?? 'Unknown';
              final replyUserPicture = replyUserData['userPicture'] ?? reply['userPicture'] ?? '';

              return Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundImage: replyUserPicture.isNotEmpty
                        ? MemoryImage(base64Decode(replyUserPicture))
                        : const AssetImage('assets/images/defaultUser.png') as ImageProvider,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      replyUserName,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  Text(
                    formatTimeDifference(reply['timestamp']?.toDate() ?? DateTime.now()),
                    style: TextStyle(color: Colors.grey[600], fontSize: 10),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 4),
          Text(
            reply['reply'] ?? 'No reply',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  isReplyLiked ? Icons.favorite : Icons.favorite_border,
                  color: Colors.red,
                  size: 14,
                ),
                onPressed: onToggleLike,
              ),
              Text('$replyLikeCount', style: const TextStyle(fontSize: 10)),
            ],
          ),
        ],
      ),
    );
  }
}