
pipeline {
    agent any

    options {
        skipDefaultCheckout()
    }

    environment {
        TEST_IMAGE = 'python:3.13-slim'
        IMAGE_NAME = 'ai-devops-platform'
        DOCKERFILE_PATH = 'Dockerfile'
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
                sh 'docker buildx version'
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

        stage('Build Docker Image') {
            steps {
                echo 'Building application Docker image...'

                sh '''
                    set -eu

                    IMAGE_TAG="${IMAGE_NAME}:ci-${BUILD_NUMBER}"
                    GIT_REVISION=$(git rev-parse HEAD)

                    echo "Building image: $IMAGE_TAG"
                    echo "Git revision: $GIT_REVISION"

                    docker buildx build \
                        --load \
                        -f "$DOCKERFILE_PATH" \
                        --label "org.opencontainers.image.revision=$GIT_REVISION" \
                        -t "$IMAGE_TAG" \
                        .

                    echo "Docker image built successfully: $IMAGE_TAG"

                    docker image inspect "$IMAGE_TAG" --format='Image ID: {{.Id}}'
                    docker images "$IMAGE_NAME"
                '''
            }
        }
    }

    post {
        success {
            echo 'Pipeline completed successfully.'
            echo "Docker image: ${IMAGE_NAME}:ci-${BUILD_NUMBER}"
        }

        failure {
            echo 'Pipeline failed. Check console output.'
        }
    }
}
