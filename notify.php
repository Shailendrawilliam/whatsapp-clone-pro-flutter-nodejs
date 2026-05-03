<?php
// This script acts as your secure backend to send FCM push notifications.
// You must upload this to Hostinger alongside your firebase-adminsdk.json

header("Access-Control-Allow-Origin: *");
header("Access-Control-Allow-Methods: POST");
header("Content-Type: application/json");

// Read incoming JSON payload from Flutter
$data = json_decode(file_get_contents('php://input'), true);

if (!isset($data['token']) || !isset($data['title']) || !isset($data['body'])) {
    http_response_code(400);
    echo json_encode(["error" => "Missing required fields: token, title, or body."]);
    exit;
}

$deviceToken = $data['token'];
$title = $data['title'];
$body = $data['body'];

$serviceAccountKeyPath = 'firebase-adminsdk.json';

if (!file_exists($serviceAccountKeyPath)) {
    http_response_code(500);
    echo json_encode(["error" => "Service account key file not found."]);
    exit;
}

// Function to get an OAuth2 token using the service account JSON
// Note: This is a simplified method. For a real production app, use the official Google API Client Library for PHP.
function getAccessToken($serviceAccountKeyPath)
{
    $keyFile = json_decode(file_get_contents($serviceAccountKeyPath), true);
    $jwtHeader = base64_encode(json_encode(["alg" => "RS256", "typ" => "JWT"]));
    $now = time();
    $jwtClaim = base64_encode(json_encode([
        "iss" => $keyFile['client_email'],
        "scope" => "https://www.googleapis.com/auth/firebase.messaging",
        "aud" => $keyFile['token_uri'],
        "exp" => $now + 3600,
        "iat" => $now
    ]));

    // Sign the JWT
    $signature = '';
    openssl_sign($jwtHeader . "." . $jwtClaim, $signature, $keyFile['private_key'], "sha256WithRSAEncryption");
    $jwt = $jwtHeader . "." . $jwtClaim . "." . base64_encode($signature);

    // Exchange JWT for Access Token
    $ch = curl_init();
    curl_setopt($ch, CURLOPT_URL, $keyFile['token_uri']);
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_POSTFIELDS, http_build_query([
        'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        'assertion' => $jwt
    ]));
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    $response = curl_exec($ch);
    curl_close($ch);

    $responseData = json_decode($response, true);
    return $responseData['access_token'] ?? null;
}

$accessToken = getAccessToken($serviceAccountKeyPath);

if (!$accessToken) {
    http_response_code(500);
    echo json_encode(["error" => "Failed to get access token."]);
    exit;
}

// The project ID from your service account JSON
$keyFile = json_decode(file_get_contents($serviceAccountKeyPath), true);
$projectId = $keyFile['project_id'];

// Send the FCM HTTP v1 request
$fcmUrl = "https://fcm.googleapis.com/v1/projects/" . $projectId . "/messages:send";

$notificationData = [
    "message" => [
        "token" => $deviceToken,
        "notification" => [
            "title" => $title,
            "body" => $body
        ],
        "android" => [
            "priority" => "high"
        ]
    ]
];

$headers = [
    'Authorization: Bearer ' . $accessToken,
    'Content-Type: application/json'
];

$ch = curl_init();
curl_setopt($ch, CURLOPT_URL, $fcmUrl);
curl_setopt($ch, CURLOPT_POST, true);
curl_setopt($ch, CURLOPT_HTTPHEADER, $headers);
curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($notificationData));

$response = curl_exec($ch);
$httpcode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
curl_close($ch);

if ($httpcode == 200) {
    echo json_encode(["success" => true, "response" => json_decode($response)]);
} else {
    http_response_code(500);
    echo json_encode(["error" => "FCM Request Failed", "details" => json_decode($response)]);
}
?>