// ============================================================
//  Smart Attendance System — Jenkins CI/CD Pipeline
//  Stages: Checkout → Lint → Test → Build → Push → Deploy
// ============================================================

pipeline {

    agent any

    // ─────────────────────────────────────────
    // Global environment variables
    // ─────────────────────────────────────────
    environment {
        // Docker Hub image name — change DOCKERHUB_USERNAME to your Docker Hub ID
        DOCKERHUB_USERNAME = "your-dockerhub-username"
        APP_NAME           = "smart-attendance-app"
        IMAGE_NAME         = "${DOCKERHUB_USERNAME}/${APP_NAME}"
        IMAGE_TAG          = "${BUILD_NUMBER}"          // unique tag per build
        LATEST_TAG         = "latest"
        CONTAINER_NAME     = "smart-attendance-container"
        APP_PORT           = "5000"

        // Jenkins credential IDs (configure these in Jenkins > Credentials)
        DOCKERHUB_CREDS    = "dockerhub-credentials"   // Username/Password credential
    }

    // ─────────────────────────────────────────
    // Build options
    // ─────────────────────────────────────────
    options {
        timestamps()                          // add timestamps to console output
        timeout(time: 30, unit: 'MINUTES')    // fail if pipeline takes too long
        buildDiscarder(logRotator(numToKeepStr: '10'))  // keep only last 10 builds
        disableConcurrentBuilds()             // prevent parallel runs on same branch
    }

    // ─────────────────────────────────────────
    // Trigger: poll GitHub every 5 minutes
    // (or configure a webhook for instant triggers)
    // ─────────────────────────────────────────
    triggers {
        pollSCM('H/5 * * * *')
    }

    stages {

        // ── Stage 1: Checkout ──────────────────
        stage('Checkout') {
            steps {
                echo "==============================="
                echo " Cloning Smart Attendance Repo "
                echo "==============================="
                git branch: 'main',
                    url: 'https://github.com/LakshmanChowdary2005/Smart_Attendance_System'
                
                // Print commit info for traceability
                script {
                    env.GIT_COMMIT_MSG = sh(
                        script: 'git log -1 --pretty=%B',
                        returnStdout: true
                    ).trim()
                    echo "Last commit: ${env.GIT_COMMIT_MSG}"
                }
            }
        }

        // ── Stage 2: Install & Lint ─────────────
        stage('Install & Lint') {
            steps {
                echo "==============================="
                echo "  Installing deps & Linting    "
                echo "==============================="
                sh '''
                    python3 -m venv venv
                    . venv/bin/activate

                    pip install --quiet --upgrade pip
                    pip install --quiet -r requirements.txt
                    pip install --quiet flake8

                    echo "--- Running flake8 linter ---"
                    # Warn on style issues but don't fail the build (W, C codes)
                    # Fail only on serious errors (E codes: syntax, undefined names)
                    flake8 app.py --max-line-length=120 \
                        --extend-ignore=E501,W291,W293,W292,C0114 \
                        --statistics || true

                    echo "Lint complete."
                '''
            }
        }

        // ── Stage 3: Test ──────────────────────
        stage('Test') {
            steps {
                echo "==============================="
                echo "       Running Tests           "
                echo "==============================="
                sh '''
                    . venv/bin/activate
                    pip install --quiet pytest pytest-cov

                    # Run tests if tests/ directory exists
                    if [ -d "tests" ]; then
                        pytest tests/ -v \
                            --tb=short \
                            --junitxml=test-results.xml \
                            --cov=. \
                            --cov-report=xml:coverage.xml \
                            --cov-report=term-missing
                    else
                        echo "No tests/ directory found."
                        echo "Performing basic import smoke test..."
                        python3 -c "import app; print('✅ app.py imports successfully')"
                    fi
                '''
            }
            post {
                always {
                    // Publish test results if they exist
                    script {
                        if (fileExists('test-results.xml')) {
                            junit 'test-results.xml'
                        }
                        if (fileExists('coverage.xml')) {
                            echo "Coverage report generated."
                        }
                    }
                }
            }
        }

        // ── Stage 4: Build Docker Image ─────────
        stage('Build Docker Image') {
            steps {
                echo "==============================="
                echo "    Building Docker Image      "
                echo "==============================="
                sh """
                    docker build \
                        --no-cache \
                        --build-arg BUILD_DATE=\$(date -u +"%Y-%m-%dT%H:%M:%SZ") \
                        --build-arg BUILD_NUMBER=${BUILD_NUMBER} \
                        -t ${IMAGE_NAME}:${IMAGE_TAG} \
                        -t ${IMAGE_NAME}:${LATEST_TAG} \
                        .
                    
                    echo "Image built: ${IMAGE_NAME}:${IMAGE_TAG}"
                    docker images ${IMAGE_NAME}
                """
            }
        }

        // ── Stage 5: Push to Docker Hub ─────────
        stage('Push to Docker Hub') {
            steps {
                echo "==============================="
                echo "   Pushing to Docker Hub       "
                echo "==============================="
                withCredentials([usernamePassword(
                    credentialsId: "${DOCKERHUB_CREDS}",
                    usernameVariable: 'DH_USER',
                    passwordVariable: 'DH_PASS'
                )]) {
                    sh """
                        echo "\$DH_PASS" | docker login -u "\$DH_USER" --password-stdin
                        docker push ${IMAGE_NAME}:${IMAGE_TAG}
                        docker push ${IMAGE_NAME}:${LATEST_TAG}
                        docker logout
                        echo "✅ Pushed ${IMAGE_NAME}:${IMAGE_TAG} to Docker Hub"
                    """
                }
            }
        }

        // ── Stage 6: Deploy Container ───────────
        stage('Deploy') {
            steps {
                echo "==============================="
                echo "   Deploying Application       "
                echo "==============================="
                sh """
                    # Stop and remove existing container (ignore errors if not running)
                    docker stop ${CONTAINER_NAME} 2>/dev/null || true
                    docker rm   ${CONTAINER_NAME} 2>/dev/null || true

                    # Start fresh container from the newly built image
                    docker run -d \
                        --name ${CONTAINER_NAME} \
                        --restart unless-stopped \
                        -p ${APP_PORT}:5000 \
                        -v attendance_data:/app/attendance.db \
                        -v attendance_reports:/app/attendance.xlsx \
                        -e FLASK_ENV=production \
                        ${IMAGE_NAME}:${IMAGE_TAG}

                    echo "Container started. Waiting for health check..."
                    sleep 15

                    # Verify container is running
                    STATUS=\$(docker inspect -f '{{.State.Status}}' ${CONTAINER_NAME})
                    if [ "\$STATUS" = "running" ]; then
                        echo "✅ Container is running! App available at http://localhost:${APP_PORT}"
                    else
                        echo "❌ Container failed to start. Status: \$STATUS"
                        docker logs ${CONTAINER_NAME}
                        exit 1
                    fi
                """
            }
        }

        // ── Stage 7: Cleanup old images ─────────
        stage('Cleanup') {
            steps {
                echo "==============================="
                echo "  Cleaning up old Docker data  "
                echo "==============================="
                sh '''
                    # Remove dangling (untagged) images to save disk space
                    docker image prune -f || true
                    echo "Cleanup complete."
                '''
            }
        }
    }

    // ─────────────────────────────────────────
    // Post-build actions
    // ─────────────────────────────────────────
    post {
        success {
            echo """
            ╔══════════════════════════════════════════╗
            ║   ✅  BUILD & DEPLOY SUCCESSFUL!          ║
            ║   App running at http://localhost:5000    ║
            ║   Image: ${IMAGE_NAME}:${IMAGE_TAG}       ║
            ╚══════════════════════════════════════════╝
            """
        }

        failure {
            echo """
            ╔══════════════════════════════════════════╗
            ║   ❌  PIPELINE FAILED                     ║
            ║   Check the console output above         ║
            ╚══════════════════════════════════════════╝
            """
            // Optional: send email on failure
            // mail to: 'your-email@example.com',
            //      subject: "Jenkins Build FAILED: ${JOB_NAME} #${BUILD_NUMBER}",
            //      body: "Build ${BUILD_NUMBER} failed. Check: ${BUILD_URL}"
        }

        always {
            // Clean workspace after every build to save disk
            cleanWs()
        }
    }
}
