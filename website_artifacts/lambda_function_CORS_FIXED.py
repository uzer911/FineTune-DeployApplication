import json
import boto3

# ✅ FIXED: Added CORS headers + proper SageMaker response formatting
# Problem was: Browser blocked requests between CloudFront and API Gateway (CORS error)
# Fix: Lambda now returns Access-Control-Allow-Origin: * on every response

sagemaker_runtime = boto3.client('sagemaker-runtime', region_name='us-east-1')
ENDPOINT_NAME = 'cloudage-genai-application'

CORS_HEADERS = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token',
    'Access-Control-Allow-Methods': 'OPTIONS,POST'
}

def lambda_handler(event, context):
    # Handle CORS preflight request from browser
    if event.get('httpMethod') == 'OPTIONS':
        return {
            'statusCode': 200,
            'headers': CORS_HEADERS,
            'body': ''
        }

    try:
        body = json.loads(event.get('body', '{}'))
        inputs = body.get('inputs', '')
        parameters = body.get('parameters', {'max_new_tokens': 400})

        if not inputs:
            return {
                'statusCode': 400,
                'headers': CORS_HEADERS,
                'body': json.dumps({'error': 'No input provided'})
            }

        payload = json.dumps({'inputs': inputs, 'parameters': parameters})

        # Call SageMaker endpoint
        response = sagemaker_runtime.invoke_endpoint(
            EndpointName=ENDPOINT_NAME,
            ContentType='application/json',
            Body=payload
        )

        raw = response['Body'].read().decode('utf-8')

        # Normalize response into [{"generated_text": "..."}] format for frontend
        try:
            result = json.loads(raw)
            if isinstance(result, list):
                formatted = result
            elif isinstance(result, dict) and 'generated_text' in result:
                formatted = [result]
            elif isinstance(result, str):
                formatted = [{'generated_text': result}]
            else:
                formatted = [{'generated_text': str(result)}]
        except (json.JSONDecodeError, ValueError):
            # Model returned plain string (not JSON)
            formatted = [{'generated_text': raw}]

        return {
            'statusCode': 200,
            'headers': CORS_HEADERS,
            'body': json.dumps(formatted)
        }

    except Exception as e:
        return {
            'statusCode': 500,
            'headers': CORS_HEADERS,
            'body': json.dumps({'error': str(e)})
        }
