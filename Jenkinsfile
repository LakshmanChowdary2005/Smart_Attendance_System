pipeline {
    agent any

    environment {
        APP_IMAGE = "smart-attendance-app"
        APP_CONTAINER = "smart-attendance-container"
    }

    stages {

        stage('Clone Repository') {
            steps {
                git branch: 'main', url: 'https://github.com/LakshmanChowdary2005/Smart_Attendance_System'
            }
        }

        stage('Build Docker Image') {
            steps {
                bat 'docker build -t %APP_IMAGE% .'
            }
        }

        stage('Run Container') {
            steps {
                bat '''
                    docker stop %APP_CONTAINER% 2>nul
                    docker rm %APP_CONTAINER% 2>nul
                    docker run -d -p 5000:5000 --name %APP_CONTAINER% %APP_IMAGE%
                '''
            }
        }
    }

    post {
        success {
            echo 'Application running at: http://localhost:5000 🚀'
        }
        failure {
            echo 'Pipeline failed ❌'
        }
    }
}