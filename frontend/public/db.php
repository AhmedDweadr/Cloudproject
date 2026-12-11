<?php
const CATEGORIES = ['Electrical','Plumbing','Air Conditioning','Furniture','Cleaning','Other'];
const STATUSES = ['Pending','In Progress','Resolved'];
function db(): PDO {
    static $pdo = null;
    if (!$pdo) {
        $dsn = 'mysql:host=' . getenv('DB_HOST') . ';dbname=' . getenv('DB_NAME') . ';charset=utf8mb4';
        $pdo = new PDO($dsn, getenv('DB_USER'), getenv('DB_PASS'), [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        ]);
    }
    return $pdo;
}
function e($s): string { return htmlspecialchars((string)$s, ENT_QUOTES, 'UTF-8'); }
function header_html(string $title): void { ?>
<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= e($title) ?> – SOMRS</title><link rel="stylesheet" href="style.css"></head><body>
<nav><strong>SOMRS</strong><a href="index.php">Submit report</a><a href="status.php">Check status</a><a href="staff.php">Staff</a></nav>
<main>
<?php }
function footer_html(): void { echo "</main></body></html>"; }
