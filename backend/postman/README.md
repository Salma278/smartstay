# SmartStay Backend Postman Collection

This folder contains a generated Postman collection for SmartStay backend routes.

## Files

- `SmartStayBackendRoutes.postman_collection.json`
  - Import this file in Postman to run requests for the backend API.

## How to use

1. Open Postman.
2. Import the collection file `SmartStayBackendRoutes.postman_collection.json`.
3. Configure the following collection variables or environment variables:
   - `base_url` — backend URL, e.g. `http://localhost:1337`
   - `student_token` — JWT for a student user
   - `owner_token` — JWT for an owner user
   - `admin_token` — JWT for an admin user
   - `id`, `receiverId`, `logementId`, `reviewId`, `notificationId`, `conversationId`, `reservationId`, `favoriteId`, `imageId` — sample IDs for path params
4. Run the requests in the collection.

## Running the route tester script

From `backend` folder, use:

```powershell
$env:BACKEND_URL = "http://localhost:1337"
$env:STUDENT_EMAIL = "test@student.com"
$env:STUDENT_PASSWORD = "Password123!"
$env:OWNER_EMAIL = "owner@example.com"
$env:OWNER_PASSWORD = "Password123!"
$env:ADMIN_EMAIL = "admin@example.com"
$env:ADMIN_PASSWORD = "Password123!"
$env:TEST_UPLOAD_FILE_PATH = "C:\path\to\image.jpg"
node .\scripts\test-backend-routes.js
```

To regenerate the Postman collection from the route definitions:

```powershell
node .\scripts\test-backend-routes.js --generate-postman
```
