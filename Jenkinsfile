pipeline {
    agent any

    options {
        // Prevent concurrent pipeline executions
        disableConcurrentBuilds()

        // Add timestamps to console logs
        timestamps()

        // Retain only the latest 20 builds
        buildDiscarder(logRotator(
            numToKeepStr: '20',
            artifactNumToKeepStr: '10'
        ))

        // Add a maximum pipeline execution time
        timeout(time: 60, unit: 'MINUTES')
    }

    tools {
        jdk 'jdk21'
        maven 'maven3'
    }

    environment {
        DOCKERHUB_CREDENTIALS = 'dockerhub-creds'
        SONAR_SERVER = 'SonarQube'

        IMAGE_REPO = 'suri175/habitapp'

        DEPLOY_REPO = 'git@github.com:sndrydv/HabitApp-GitOps.git'
        DEPLOY_BRANCH = 'main'
        HELM_VALUES = 'helm/habitapp/values.yaml'
    }

    triggers {
        // Trigger only from the application repository webhook
        githubPush()
    }

    stages {

        stage('Checkout') {
            steps {
                checkout scm

                script {
                    env.GIT_COMMIT_SHORT = sh(
                        script: 'git rev-parse --short=12 HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_TAG = env.GIT_COMMIT_SHORT
                    env.FULL_IMAGE = "${IMAGE_REPO}:${IMAGE_TAG}"

                    echo "Building image: ${FULL_IMAGE}"
                }
            }
        }

        stage('Maven Compile') {
            steps {
                sh 'mvn -B clean compile'
            }
        }

        stage('Unit Test') {
            steps {
                sh 'mvn -B test'
            }

            post {
                always {
                    junit(
                        allowEmptyResults: true,
                        testResults: 'target/surefire-reports/*.xml'
                    )
                }
            }
        }

        stage('Maven Package') {
            steps {
                sh 'mvn -B package -DskipTests'
            }
        }

        stage('SonarQube Analysis') {
            steps {
                withSonarQubeEnv("${SONAR_SERVER}") {
                    sh 'mvn -B sonar:sonar'
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 10, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        stage('Docker Build') {
            steps {
                sh """
                    docker build \
                      -t ${FULL_IMAGE} \
                      .
                """
            }
        }

        stage('Docker Push') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: "${DOCKERHUB_CREDENTIALS}",
                        usernameVariable: 'DOCKER_USER',
                        passwordVariable: 'DOCKER_TOKEN'
                    )
                ]) {
                    sh '''
                        set -e

                        echo "$DOCKER_TOKEN" | docker login \
                          -u "$DOCKER_USER" \
                          --password-stdin

                        docker push "$FULL_IMAGE"

                        docker logout
                    '''
                }
            }
        }

        stage('Update Helm Values') {
            steps {
                sshagent(credentials: ['github-gitops-ssh']) {
                    sh '''
                        set -e

                        echo "Updating GitOps repository..."

                        mkdir -p ~/.ssh
                        ssh-keyscan -H github.com >> ~/.ssh/known_hosts

                        rm -rf gitops

                        git clone \
                          --branch "$DEPLOY_BRANCH" \
                          "$DEPLOY_REPO" \
                          gitops

                        cd gitops

                        echo "Updating Helm image tag..."

                        sed -i "/^image:/,/^[^ ]/ s/^  tag:.*/  tag: \\"$IMAGE_TAG\\"/" \
                          "$HELM_VALUES"

                        echo "Current Helm image configuration:"

                        grep -A3 "^image:" "$HELM_VALUES"

                        git config user.name "Jenkins CI"
                        git config user.email "jenkins@example.com"

                        git add "$HELM_VALUES"

                        if git diff --cached --quiet; then

                            echo "No deployment change detected."

                        else

                            git commit -m "Deploy HabitApp image $IMAGE_TAG"

                            git push origin "$DEPLOY_BRANCH"

                            echo "GitOps repository updated successfully."

                        fi
                    '''
                }
            }
        }
    }

    post {

        success {
            echo """
            ==========================================
                  HABITAPP CI PIPELINE SUCCESS
            ==========================================
            Docker Image: ${IMAGE_REPO}:${IMAGE_TAG}

            GitOps Repository:
            ${DEPLOY_REPO}

            Argo CD will reconcile the GitOps changes.
            ==========================================
            """
        }

        failure {
            echo """
            ==========================================
                  HABITAPP CI PIPELINE FAILED
            ==========================================
            Please check Jenkins console output.
            ==========================================
            """
        }

        always {
            echo "Pipeline completed: ${currentBuild.currentResult}"

            // Clean workspace after pipeline execution
            cleanWs(
                deleteDirs: true,
                notFailBuild: true
            )
        }
    }
}