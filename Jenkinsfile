pipeline {
    agent any

    options {
        skipDefaultCheckout()
        disableConcurrentBuilds()
    }

    parameters {
        choice(
            name: 'TEST_IMAGE',
            choices: [
                'python:3.13-slim',
                'python:3.12-slim'
            ],
            description: 'Python Docker image used for automated testing'
        )

        string(
            name: 'IMAGE_NAME',
            defaultValue: 'ai-devops-platform',
            description: 'Local application Docker image name',
            trim: true
        )

        string(
            name: 'DOCKERFILE_PATH',
            defaultValue: 'Dockerfile',
            description: 'Relative path to the application Dockerfile',
            trim: true
        )

        choice(
            name: 'APP_ENV',
            choices: [
                'development',
                'testing'
            ],
            description: 'Application environment used during automated testing'
        )
    }

    environment {
        TEST_IMAGE = "${params.TEST_IMAGE != null ? params.TEST_IMAGE : 'python:3.13-slim'}"
        IMAGE_NAME = "${params.IMAGE_NAME != null ? params.IMAGE_NAME : 'ai-devops-platform'}"
        DOCKERFILE_PATH = "${params.DOCKERFILE_PATH != null ? params.DOCKERFILE_PATH : 'Dockerfile'}"
        APP_ENV = "${params.APP_ENV != null ? params.APP_ENV : 'development'}"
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

        stage('Validate Configuration') {
            steps {
                echo 'Validating reusable pipeline configuration...'

                sh '''
                    set -eu

                    case "$TEST_IMAGE" in
                        python:3.13-slim|python:3.12-slim)
                            ;;
                        *)
                            echo "ERROR: Unsupported test image."
                            exit 1
                            ;;
                    esac

                    if ! printf '%s\\n' "$IMAGE_NAME" | grep -Eq '^[a-z0-9]+([._-][a-z0-9]+)*$'; then
                        echo "ERROR: Invalid local Docker image name."
                        exit 1
                    fi

                    case "$DOCKERFILE_PATH" in
                        ""|/*|*..*)
                            echo "ERROR: Invalid Dockerfile path."
                            exit 1
                            ;;
                    esac

                    if [ ! -f "$DOCKERFILE_PATH" ]; then
                        echo "ERROR: Dockerfile not found: $DOCKERFILE_PATH"
                        exit 1
                    fi

                    WORKSPACE_ROOT=$(realpath .)
                    RESOLVED_DOCKERFILE=$(realpath -- "$DOCKERFILE_PATH")

                    case "$RESOLVED_DOCKERFILE" in
                        "$WORKSPACE_ROOT"/*)
                            ;;
                        *)
                            echo "ERROR: Dockerfile must be inside the workspace."
                            exit 1
                            ;;
                    esac

                    case "$APP_ENV" in
                        development|testing)
                            ;;
                        *)
                            echo "ERROR: Unsupported application environment."
                            exit 1
                            ;;
                    esac

                    echo "Test image: $TEST_IMAGE"
                    echo "Application image name: $IMAGE_NAME"
                    echo "Dockerfile path: $DOCKERFILE_PATH"
                    echo "Test environment: $APP_ENV"
                    echo "Pipeline configuration validated successfully."
                '''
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
                        -e "APP_ENV=$APP_ENV" \
                        -e APP_PORT=5000 \
                        "$TEST_IMAGE" \
                        sh -c "python --version && python -m pip install --no-cache-dir -r requirements.txt && python -m pytest -v")

                    trap 'docker rm -f "$TEST_CONTAINER" >/dev/null 2>&1 || true' EXIT

                    docker cp app "$TEST_CONTAINER":/workspace/
                    docker cp ai_engine "$TEST_CONTAINER":/workspace/
                    docker cp recovery_engine "$TEST_CONTAINER":/workspace/
                    docker cp m9_dashboard "$TEST_CONTAINER":/workspace/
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
            echo "Docker image: ${env.IMAGE_NAME}:ci-${env.BUILD_NUMBER}"
        }

        failure {
            echo 'Pipeline failed. Check console output.'
        }
    }
}
