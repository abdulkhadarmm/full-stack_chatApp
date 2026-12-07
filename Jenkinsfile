pipeline {
  agent any

  environment {
    KUBECONFIG = '/var/lib/jenkins/.kube/config'
    DOCKER_REGISTRY_USER = 'abdulkhadarmm12'
    BACKEND_IMAGE = "${DOCKER_REGISTRY_USER}/chatapp-backend"
    FRONTEND_IMAGE = "${DOCKER_REGISTRY_USER}/chatapp-frontend"
  }

  stages {
    stage('Clean Up') {
      steps {
        cleanWs()
      }
    }

    stage('Checkout') {
      steps {
        git branch: 'master',
          url: 'https://github.com/abdulkhadarmm/full-stack_chatApp.git'
      }
    }

    stage('Build Docker Images') {
      steps {
        sh '''
          docker build -t ${BACKEND_IMAGE}:${BUILD_NUMBER} -t ${BACKEND_IMAGE}:latest ./backend
          docker build -t ${FRONTEND_IMAGE}:${BUILD_NUMBER} -t ${FRONTEND_IMAGE}:latest ./frontend
        '''
      }
    }

    stage('Push to Docker Hub') {
      steps {
        withCredentials([usernamePassword(
          credentialsId: 'dockerhub-creds',
          usernameVariable: 'DOCKER_USER',
          passwordVariable: 'DOCKER_PASS'
        )]) {
          sh '''
            echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin
            docker push ${BACKEND_IMAGE}:${BUILD_NUMBER}
            docker push ${BACKEND_IMAGE}:latest
            docker push ${FRONTEND_IMAGE}:${BUILD_NUMBER}
            docker push ${FRONTEND_IMAGE}:latest
            docker logout
          '''
        }
      }
    }

    stage('Deploy to Kubernetes') {
      steps {
        sh '''
          sed -i "s|${BACKEND_IMAGE}:v2|${BACKEND_IMAGE}:${BUILD_NUMBER}|g" k8s/backend-deployment.yml
          sed -i "s|${FRONTEND_IMAGE}:v2|${FRONTEND_IMAGE}:${BUILD_NUMBER}|g" k8s/frontend-deployment.yml
          kubectl apply -f k8s/
          kubectl rollout status deployment/backend-deployment -n chat-app --timeout=120s
          kubectl rollout status deployment/frontend-deployment -n chat-app --timeout=120s
        '''
      }
    }

    stage('Verify Health') {
      steps {
        sh 'python3 scripts/health_check.py'
      }
    }
  }

  post {
    always {
      sh 'docker image prune -f'
    }
  }
}
