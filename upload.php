<?php
// Security headers to allow CORS if needed
header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: POST");

// Define the directory where you want to save files
// Make sure this folder exists on your server and has write permissions (chmod 755 or 777)
$target_dir = "uploads/";

// Create the uploads folder if it doesn't exist
if (!file_exists($target_dir)) {
    mkdir($target_dir, 0777, true);
}

if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_FILES['file'])) {
    
    // Generate a unique file name to prevent overwriting
    $file_extension = pathinfo($_FILES["file"]["name"], PATHINFO_EXTENSION);
    $unique_filename = uniqid() . '-' . time() . '.' . $file_extension;
    $target_file = $target_dir . $unique_filename;

    if (move_uploaded_file($_FILES["file"]["tmp_name"], $target_file)) {
        // Construct the full URL to the file
        // e.g., https://yourdomain.com/uploads/filename.jpg
        $protocol = isset($_SERVER['HTTPS']) && $_SERVER['HTTPS'] === 'on' ? "https" : "http";
        $host = $_SERVER['HTTP_HOST'];
        // Remove 'upload.php' from the end of the request URI
        $base_uri = str_replace(basename($_SERVER['PHP_SELF']), '', $_SERVER['REQUEST_URI']);
        
        $file_url = $protocol . "://" . $host . $base_uri . $target_file;
        
        // Return the plain URL
        echo $file_url;
    } else {
        http_response_code(500);
        echo "Error uploading file to server.";
    }
} else {
    http_response_code(400);
    echo "Invalid request. Please send a POST request with a 'file' parameter.";
}
?>
