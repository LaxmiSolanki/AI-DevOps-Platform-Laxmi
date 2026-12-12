
pipeline {
    agent any

    options {
        skipDefaultCheckout()
    }

    environment {
        TEST_IMAGE = 'python:3.13-slim'
    }

    stages {
        stage('Checkout') {
            steps {
                echo 'Checking out source code from GitHub...'
                checkout scm
                sh 'git log -1 --oneline'
                sh 'ls -la'
            }
        }

        stage('Verify Environment') {
            steps {
                echo 'Verifying Jenkins build environment...'
                sh 'git --version'
                sh 'docker version'
            }
        }

        stage('Automated Tests') {
            steps {
                echo 'Running automated tests inside Docker...'

                sh '''
                    set -eu

                    TEST_CONTAINER=$(docker create \
                        -w /workspace \
                        -e APP_ENV=development \
                        -e APP_PORT=5000 \
                        "$TEST_IMAGE" \
                        sh -c "python --version && python -m pip install --no-cache-dir -r requirements.txt && python -m pytest -v")

                    trap 'docker rm -f "$TEST_CONTAINER" >/dev/null 2>&1 || true' EXIT

                    docker cp app "$TEST_CONTAINER":/workspace/
                    docker cp tests "$TEST_CONTAINER":/workspace/
                    docker cp requirements.txt "$TEST_CONTAINER":/workspace/
                    docker cp pytest.ini "$TEST_CONTAINER":/workspace/

                    docker start -a "$TEST_CONTAINER"

                    TEST_EXIT_CODE=$(docker inspect --format='{{.State.ExitCode}}' "$TEST_CONTAINER")

                    exit "$TEST_EXIT_CODE"
                '''
            }
        }
    }

    post {
        success {
            echo 'Pipeline completed successfully.'
        }

        failure {
            echo 'Pipeline failed. Check console output.'
        }
    }
}
