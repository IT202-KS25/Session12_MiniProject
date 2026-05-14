DROP DATABASE IF EXISTS social_network_db;
CREATE DATABASE social_network_db;
USE social_network_db;

-- 1. Users
CREATE TABLE Users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. Posts
CREATE TABLE Posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE 
);

-- 5.1 Hiệu năng truy vấn (Performance)
-- REQ-06: Tối ưu hóa Newsfeed
CREATE INDEX idx_post_created_at ON posts(created_at);

-- 3. Comments
CREATE TABLE Comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (post_id) REFERENCES Posts(post_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE  -- 5.2 Toàn vẹn dữ liệu (Data Integrity), REQ-07: Xóa dữ liệu phân tầng (Cascade Delete)
);

-- 4. Friends
CREATE TABLE Friends (
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    status VARCHAR(20) NOT NULL,

    PRIMARY KEY (user_id, friend_id),

    FOREIGN KEY (user_id) REFERENCES Users(user_id),
    FOREIGN KEY (friend_id) REFERENCES Users(user_id) ON DELETE CASCADE, -- 5.2 Toàn vẹn dữ liệu (Data Integrity), REQ-07: Xóa dữ liệu phân tầng (Cascade Delete)

    CHECK (status IN ('pending', 'accepted')),
    CHECK (user_id <> friend_id)
);

-- 5. Likes
CREATE TABLE Likes (
    user_id INT NOT NULL,
    post_id INT NOT NULL,

    PRIMARY KEY (user_id, post_id),

    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE, -- 5.2 Toàn vẹn dữ liệu (Data Integrity), REQ-07: Xóa dữ liệu phân tầng (Cascade Delete)
    FOREIGN KEY (post_id) REFERENCES Posts(post_id)
);

-- insert du lieu
-- USERS
INSERT INTO users (username, password, email) VALUES
('anhdev', 'hashed_123', 'anhdev@gmail.com'),
('binhnguyen', 'hashed_456', 'binh@gmail.com'),
('chile', 'hashed_789', 'chi@gmail.com'),
('dungtran', 'hashed_abc', 'dung@gmail.com');

-- POSTS
INSERT INTO posts (user_id, content) VALUES
(1, 'Xin chào mọi người, đây là bài viết đầu tiên của tôi.'),
(1, 'Hôm nay học MySQL View và Stored Procedure.'),
(2, 'Ai đang học lập trình CSDL không?'),
(3, 'Bài viết này chưa có tương tác nào.');

-- COMMENTS
INSERT INTO comments (post_id, user_id, content) VALUES
(1, 2, 'Bài viết hay quá!'),
(1, 3, 'Chào mừng bạn đến với mạng xã hội.'),
(2, 2, 'Mình cũng đang học phần này.'),
(3, 1, 'Có mình đang học nè.');

-- LIKES
INSERT INTO likes (user_id, post_id) VALUES
(2, 1),
(3, 1),
(4, 1),
(2, 2),
(1, 3);

-- FRIENDS
INSERT INTO friends (user_id, friend_id, status) VALUES
(1, 2, 'accepted'),
(1, 3, 'accepted'),
(1, 4, 'pending'),
(2, 3, 'accepted'),
(3, 4, 'pending');

-- 4.1 Truy vấn & Phân quyền (Views)
-- REQ-01: Hiển thị hồ sơ người dùng an toàn
CREATE VIEW vw_UserInfo AS
    SELECT 
        user_id, username, email, created_at
    FROM
        users;
SELECT 
    *
FROM
    vw_UserInfo;
    
-- REQ-02: Báo cáo tương tác bài viết
DROP VIEW IF EXISTS vw_PostStatistics;
CREATE VIEW vw_PostStatistics AS
    SELECT 
        p.post_id,
        u.username,
        p.content,
        COUNT(distinct cmt.comment_id) AS "Total Comments",
        COUNT(distinct l.user_id) AS "Total Likes"
    FROM
        posts p
			JOIN
         users u ON p.user_id = u.user_id
            LEFT JOIN
        comments cmt ON cmt.post_id = p.post_id
            LEFT JOIN
        likes l ON l.post_id = p.post_id
    GROUP BY p.post_id , u.username;
    
SELECT 
    *
FROM
    vw_PostStatistics;

-- 4.2 Xử lý Nghiệp vụ (Stored Procedures)
-- REQ-03: Đăng ký người dùng mới 
DELIMITER //
CREATE PROCEDURE add_user(
	IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100),
    OUT p_status_message VARCHAR(100)
)

BEGIN
	IF EXISTS (SELECT 1 FROM users WHERE email = p_email) THEN 
		SET p_status_message = 'Email đã được sử dụng!';
	ELSE 
		INSERT INTO users(username, password, email) VALUE (p_username,p_password,p_email);
        SET p_status_message = 'Người dùng đã được thêm thành công!';
	END IF;
END //

DELIMITER ;

DROP PROCEDURE IF EXISTS add_user;

CALL add_user('newuser','123456','quocanh@gmail.com',@msg);
SELECT @msg;

-- REQ-04: Đăng bài viết mới 
DELIMITER //
CREATE PROCEDURE add_new_posts(
	IN p_user_id INT,
    IN p_content VARCHAR(1000),
    OUT p_post_id INT
)

BEGIN
	INSERT INTO posts(user_id,content ) VALUE (p_user_id,p_content);
	SELECT 
		post_id
	INTO p_post_id FROM
		posts
	ORDER BY post_id DESC
	LIMIT 1;
    
    -- Cach 2 SET p_post_id = LAST_INSERT_ID(); de lay ra ID vua duoc tao bang auto_increment
END //

DELIMITER ;

DROP PROCEDURE IF EXISTS add_new_posts;
CALL add_new_posts(1,'Hôm nay học Stored Procedure',@new_post_id);
SELECT @new_post_id;

-- REQ-05: Lấy danh sách bạn bè phân trang 
DELIMITER //
CREATE PROCEDURE search_friend(
	IN p_user_id INT,
    IN p_limit INT,
    IN p_offset INT
)

BEGIN
	SELECT
		 u.username, u.email
	FROM
		friends f
	JOIN
		users u ON u.user_id = f.friend_id
	WHERE
		f.user_id = p_user_id
	AND 
		f.status = 'accepted'
	LIMIT P_LIMIT OFFSET P_OFFSET;
END //

DELIMITER ;
DROP PROCEDURE IF EXISTS search_friend;
-- TC01: user 1 có 2 bạn accepted
CALL search_friend(1, 10, 0);